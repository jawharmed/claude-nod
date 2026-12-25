import Foundation
import Observation

/// Runs one Remote Control server per active folder, through launchd.
///
/// launchd owns the processes, so they outlive the app. This class decides when to start,
/// stop and relaunch them, and takes them back after the app restarts.
@MainActor
@Observable
public final class ServerManager {
    @MainActor
    public struct Dependencies {
        public var paths: AppPaths
        public var launch: any LaunchControl
        public var inspector: any ProcessInspecting
        public var observer: any ProcessObserving
        public var claude: any ClaudeProviding
        public var history: HistoryStore
        public var now: @MainActor () -> Date
        public var sleep: @Sendable (TimeInterval) async throws -> Void
        public var terminate: @Sendable (Int32) -> Void

        public init(
            paths: AppPaths,
            launch: any LaunchControl = Launchctl(),
            inspector: any ProcessInspecting = ProcessInspector(),
            observer: (any ProcessObserving)? = nil,
            claude: any ClaudeProviding = ClaudeProvider(),
            history: HistoryStore? = nil,
            now: @escaping @MainActor () -> Date = { .now },
            sleep: @escaping @Sendable (TimeInterval) async throws -> Void = {
                try await Task.sleep(for: .seconds($0))
            },
            terminate: @escaping @Sendable (Int32) -> Void = { kill($0, SIGTERM) }
        ) {
            self.paths = paths
            self.launch = launch
            self.inspector = inspector
            self.observer = observer ?? KernelProcessObserver()
            self.claude = claude
            self.history = history ?? HistoryStore(file: paths.history)
            self.now = now
            self.sleep = sleep
            self.terminate = terminate
        }
    }

    /// Bookkeeping the interface never shows.
    private struct Runtime {
        /// Changes with every start or stop, so an older asynchronous step knows it lost its turn.
        var generation = 0
        var policy = RestartPolicy()
        var lastProblem: ServerProblem?
        var lastActivity = Date.distantPast
        var lastProcessorTime: TimeInterval = 0
        var process: (any ObservationToken)?
        var log: LogTail?
        var retry: Task<Void, Never>?
        var release: Task<Void, Never>?
        var refresh: Task<Void, Never>?
    }

    private static let stopTimeout = 25.0
    private static let pollInterval = 0.25
    /// Leaves a message that waited for the server the time to reach its session.
    private static let releaseDelay: TimeInterval = 5
    private static let releaseAttempts = 6
    /// Processor time that shows a session at work while its activity is being read.
    private static let workingProcessorTime: TimeInterval = 0.2
    /// An idle session uses well under a second of processor time in five minutes.
    private static let idleProcessorTime: TimeInterval = 2

    public private(set) var states: [UUID: ServerState] = [:]
    /// Started outside the app, such as in a terminal. Only read while the panel is open.
    public private(set) var otherSessions: [ListedSession] = []
    public private(set) var isOnline = true
    public private(set) var isPausedOnBattery = false
    /// Saved by the owner through `onConfigChange`.
    public private(set) var config: AppConfig

    @ObservationIgnored public var onConfigChange: (AppConfig) -> Void = { _ in }
    @ObservationIgnored public var onProblem: (FolderConfig, ServerProblem) -> Void = { _, _ in }
    @ObservationIgnored public var onSessionStarted: () -> Void = {}

    @ObservationIgnored private var runtimes: [UUID: Runtime] = [:]
    /// The last launchd operation of each folder. The next one waits for it.
    @ObservationIgnored private var operations: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var installation: ClaudeInstallation?
    @ObservationIgnored private let dependencies: Dependencies

    public init(config: AppConfig, dependencies: Dependencies) {
        self.config = config
        self.dependencies = dependencies
    }

    // MARK: - Reading

    public func state(of id: UUID) -> ServerState { states[id] ?? ServerState() }

    public var runningFolders: [FolderConfig] { config.folders.filter { state(of: $0.id).phase.isUp } }
    public var engagedFolders: [FolderConfig] { config.folders.filter { state(of: $0.id).phase.isEngaged } }
    public var totalMemory: UInt64 { states.values.reduce(0) { $0 + $1.memory } }
    public var sessionCount: Int { states.values.reduce(0) { $0 + $1.sessions.count } }
    public var runningSince: Date? { runningFolders.compactMap { state(of: $0.id).startedAt }.min() }

    public var firstProblem: (folder: FolderConfig, problem: ServerProblem)? {
        for folder in config.folders {
            if case .failed(let problem) = state(of: folder.id).phase { return (folder, problem) }
        }
        return nil
    }

    // MARK: - Configuration

    public func updateConfig(_ change: (inout AppConfig) -> Void) {
        var updated = config
        change(&updated)
        guard updated != config else { return }
        config = updated
        onConfigChange(updated)
    }

    private func folder(_ id: UUID) -> FolderConfig? { config.folders.first { $0.id == id } }

    private func updateFolder(_ id: UUID, _ change: (inout FolderConfig) -> Void) {
        updateConfig { config in
            guard let index = config.folders.firstIndex(where: { $0.id == id }) else { return }
            change(&config.folders[index])
        }
    }

    /// Adds a folder once, whatever spelling or link leads to it.
    @discardableResult
    public func addFolder(path: String) -> FolderConfig {
        let realPath = FolderPolicy.realPath(path) ?? path
        if let existing = config.folders.first(where: { $0.path == realPath }) {
            updateFolder(existing.id) { $0.isTemporary = false }
            return existing
        }
        let folder = FolderConfig(path: realPath)
        updateConfig { $0.folders.append(folder) }
        return folder
    }

    public func removeFolder(_ id: UUID) async {
        await stop(id)
        runtimes[id] = nil
        states[id] = nil
        dependencies.paths.logFile(for: id).remove()
        updateConfig { config in
            config.folders.removeAll { $0.id == id }
            config.resumableFolders.removeAll { $0 == id }
        }
    }

    // MARK: - Start

    public func start(_ id: UUID) async {
        guard folder(id) != nil, !state(of: id).phase.isUp, state(of: id).phase != .starting else { return }
        updateFolder(id) { $0.isActive = true }
        runtimes[id, default: Runtime()].policy.reset()
        await launch(id)
    }

    private func launch(_ id: UUID) async {
        guard let folder = folder(id) else { return }
        let generation = beginOperation(id)
        states[id, default: ServerState()].phase = .starting
        do throws(ServerProblem) {
            let claude = try await prepare(folder)
            guard isCurrent(generation, id) else { return }
            let started = await exclusively(id) { await self.launchAgent(for: folder, claude: claude, generation) }
            guard let offset = try started.get(), isCurrent(generation, id) else { return }
            let status = await dependencies.launch.status(dependencies.paths.label(for: id))
            guard isCurrent(generation, id) else { return }
            follow(id, pid: status?.pid, logOffset: offset)
            if config.startsSessionsOnDemand, folder.spawnMode != .singleSession { releaseFirstSession(id) }
        } catch {
            guard isCurrent(generation, id) else { return }
            recover(id, from: error, ranFor: 0)
        }
    }

    /// Runs one launchd operation at a time per folder, so a stop always finds the server
    /// that a start was still creating.
    private func exclusively<Value: Sendable>(
        _ id: UUID, _ operation: @escaping @MainActor () async -> Value
    ) async -> Value {
        let previous = operations[id]
        let current = Task {
            await previous?.value
            return await operation()
        }
        operations[id] = Task { _ = await current.value }
        return await current.value
    }

    /// Everything that can be checked before starting.
    private func prepare(_ folder: FolderConfig) async throws(ServerProblem) -> ClaudeInstallation {
        // A link put in place of the folder could lead anywhere.
        guard FolderPolicy.realPath(folder.path) == folder.path else { throw .folderMissing }
        let claude = try await dependencies.claude.installation(customPath: config.claudePath)
        installation = claude
        if let duplicate = await otherServer(in: folder) { throw .alreadyRunning(pid: duplicate) }
        return claude
    }

    /// Two servers in one folder would make its sessions impossible to resume.
    private func otherServer(in folder: FolderConfig) async -> Int32? {
        let own = await dependencies.launch.status(dependencies.paths.label(for: folder.id))?.pid
        let path = FolderPolicy.realPath(folder.path)
        return dependencies.inspector.remoteControlServers()
            .first { $0.pid != own && FolderPolicy.realPath($0.directory) == path }?.pid
    }

    /// Returns where this run starts in the log, or `nil` if a newer operation took over.
    private func launchAgent(
        for folder: FolderConfig, claude: ClaudeInstallation, _ generation: Int
    ) async -> Result<UInt64?, ServerProblem> {
        let paths = dependencies.paths
        let label = paths.label(for: folder.id)
        do {
            await unloadAndWait(label)
            guard isCurrent(generation, folder.id) else { return .success(nil) }
            let log = paths.logFile(for: folder.id)
            try log.prepareForStart()
            let offset = log.size
            let agent = LaunchAgent(
                label: label, folder: folder, claudePath: claude.path,
                environment: claude.environment, logFile: log.url)
            try agent.write(to: paths.agentFile(for: folder.id))
            try await dependencies.launch.load(paths.agentFile(for: folder.id))
            try await dependencies.launch.start(label)
            return .success(offset)
        } catch let error as LaunchError {
            return .failure(.other(error.message))
        } catch {
            return .failure(.other(error.localizedDescription))
        }
    }

    /// Watches a server that just started, or one that outlived the previous app.
    private func follow(_ id: UUID, pid: Int32?, logOffset: UInt64) {
        runtimes[id]?.lastProblem = nil
        runtimes[id]?.lastActivity = dependencies.now()
        runtimes[id]?.lastProcessorTime = 0
        runtimes[id]?.log = try? LogTail(file: dependencies.paths.logFile(for: id).url, from: logOffset) {
            [weak self] lines in self?.consume(lines, for: id)
        }
        states[id, default: ServerState()].pid = pid
        states[id]?.startedAt = pid.flatMap(dependencies.inspector.startDate) ?? dependencies.now()
        record(.serverStarted, folder: id)
        guard let pid else {
            serverDidExit(id)
            return
        }
        runtimes[id]?.process = dependencies.observer.observe(
            pid: pid,
            onFork: { [weak self] in self?.scheduleRefresh(id) },
            onExit: { [weak self] in self?.serverDidExit(id) }
        )
        runtimes[id]?.log?.readNewLines()
    }

    // MARK: - Stop

    public func stop(_ id: UUID) async {
        updateFolder(id) { folder in
            folder.isActive = false
            folder.stopsWhenIdle = false
        }
        await shutDown(id, endingIn: .stopped)
        if folder(id)?.isTemporary == true, state(of: id).phase == .stopped {
            states[id] = nil
            runtimes[id] = nil
            dependencies.paths.logFile(for: id).remove()
            updateConfig { $0.folders.removeAll { $0.id == id } }
        }
    }

    public func restart(_ id: UUID) async {
        guard folder(id) != nil else { return }
        await shutDown(id, endingIn: .stopped)
        guard state(of: id).phase == .stopped else { return }
        await start(id)
    }

    private func shutDown(_ id: UUID, endingIn phase: ServerPhase) async {
        let wasUp = state(of: id).phase.isUp
        let generation = beginOperation(id)
        states[id, default: ServerState()].phase = .stopping
        await exclusively(id) {
            await self.unloadAndWait(self.dependencies.paths.label(for: id))
            try? FileManager.default.removeItem(at: self.dependencies.paths.agentFile(for: id))
        }
        if wasUp { record(.serverStopped, folder: id) }
        guard isCurrent(generation, id) else { return }
        clear(id, phase: phase)
    }

    private func unloadAndWait(_ label: String) async {
        guard await dependencies.launch.status(label) != nil else { return }
        try? await dependencies.launch.unload(label)
        var waited = 0.0
        while waited < Self.stopTimeout, await dependencies.launch.status(label) != nil {
            try? await dependencies.sleep(Self.pollInterval)
            waited += Self.pollInterval
        }
    }

    // MARK: - All folders

    public func startAll() async {
        let known = Set(config.folders.map(\.id))
        var targets = config.resumableFolders.filter(known.contains)
        if targets.isEmpty { targets = config.folders.prefix(1).map(\.id) }
        await forEach(targets) { await self.start($0) }
    }

    public func stopAll() async {
        let engaged = engagedFolders.map(\.id)
        updateConfig { $0.resumableFolders = engaged }
        await forEach(config.folders.filter { state(of: $0.id).phase != .stopped }.map(\.id)) { await self.stop($0) }
    }

    public func restartAll() async {
        await forEach(engagedFolders.map(\.id)) { await self.restart($0) }
    }

    private func forEach(_ ids: [UUID], _ action: @escaping @MainActor (UUID) async -> Void) async {
        await withTaskGroup(of: Void.self) { group in
            for id in ids { group.addTask { await action(id) } }
        }
    }

    // MARK: - App launch

    /// Takes back servers that kept running without the app, then starts the missing ones.
    public func resume() async {
        await removeForgottenAgents()
        for folder in config.folders {
            let status = await dependencies.launch.status(dependencies.paths.label(for: folder.id))
            guard let pid = status?.pid else { continue }
            _ = beginOperation(folder.id)
            states[folder.id] = ServerState()
            states[folder.id]?.phase = .running
            updateFolder(folder.id) { $0.isActive = true }
            // Reading the log again recovers the links and the connection state.
            follow(folder.id, pid: pid, logOffset: 0)
        }
        if isPausedOnBattery { await pauseEngaged() }
        await startMissing()
    }

    /// Unloads agents whose folder left the configuration.
    private func removeForgottenAgents() async {
        let paths = dependencies.paths
        let known = Set(config.folders.map { paths.label(for: $0.id) })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: paths.launchAgents.path)) ?? []
        for file in files where file.hasPrefix(paths.labelPrefix) && file.hasSuffix(".plist") {
            let label = String(file.dropLast(".plist".count))
            guard !known.contains(label) else { continue }
            await unloadAndWait(label)
            try? FileManager.default.removeItem(at: paths.launchAgents.appending(path: file))
        }
    }

    /// Starts wanted servers that are down, except those waiting for someone to act.
    private func startMissing() async {
        let ids = config.folders.filter(\.isActive).map(\.id).filter { id in
            switch state(of: id).phase {
            case .stopped, .waitingForNetwork, .pausedOnBattery, .retrying: true
            case .failed(.repeatedFailures), .failed(.other), .failed(.claudeTooSlow): true
            default: false
            }
        }
        if isPausedOnBattery {
            for id in ids { clear(id, phase: .pausedOnBattery) }
        } else if !isOnline {
            for id in ids { clear(id, phase: .waitingForNetwork) }
        } else {
            await forEach(ids) { await self.start($0) }
        }
    }

    // MARK: - Network, sleep and battery

    public func networkDidChange(isOnline: Bool) async {
        let wasOffline = !self.isOnline
        self.isOnline = isOnline
        if isOnline, wasOffline { await startMissing() }
    }

    public func systemDidWake() async {
        // Wi-Fi needs a moment. If it takes longer, the network notification takes over.
        try? await dependencies.sleep(5)
        await startMissing()
    }

    public func setPausedOnBattery(_ isPaused: Bool) async {
        guard isPaused != isPausedOnBattery else { return }
        isPausedOnBattery = isPaused
        if isPaused {
            await pauseEngaged()
            // The charger may have come back while the servers were stopping.
            if !isPausedOnBattery { await startMissing() }
        } else {
            await startMissing()
        }
    }

    private func pauseEngaged() async {
        await forEach(engagedFolders.map(\.id)) { await self.shutDown($0, endingIn: .pausedOnBattery) }
    }

    // MARK: - Events

    func consume(_ lines: [String], for id: UUID) {
        for event in lines.compactMap(OutputParser.parse) {
            switch event {
            case .environment(let url):
                states[id]?.environmentURL = url
                runtimes[id]?.lastProblem = nil  // Older lines belong to an earlier run.
            case .ready: markRunning(id)
            case .reconnecting: if state(of: id).phase == .running { states[id]?.phase = .reconnecting }
            case .problem(let problem):
                runtimes[id]?.lastProblem = problem
                // Claude Code waits a minute before giving up on a duplicate. No need to.
                switch problem {
                case .alreadyRunning, .servedByClaudeApp:
                    if state(of: id).phase == .starting { abandon(id, for: problem) }
                default: break
                }
            }
        }
        scheduleRefresh(id)
    }

    private func markRunning(_ id: UUID) {
        let phase = state(of: id).phase
        if phase == .starting || phase == .reconnecting { states[id]?.phase = .running }
    }

    private func serverDidExit(_ id: UUID) {
        guard let folder = folder(id), state(of: id).phase != .stopping else { return }
        runtimes[id]?.log?.readNewLines()
        let problem = runtimes[id]?.lastProblem
        let duration = state(of: id).startedAt.map { dependencies.now().timeIntervalSince($0) } ?? 0
        record(.serverStopped, folder: id)
        let generation = beginOperation(id)
        clear(id, phase: .stopping)

        Task {
            let status = await dependencies.launch.status(dependencies.paths.label(for: id))
            guard isCurrent(generation, id) else { return }
            if folder.spawnMode == .singleSession, status?.lastExitWasClean == true {
                await stop(id)  // The only session ended: the server did its job.
            } else {
                recover(id, from: problem, ranFor: duration)
            }
        }
    }

    private func recover(_ id: UUID, from problem: ServerProblem?, ranFor duration: TimeInterval) {
        if let problem, problem.needsAction { return fail(id, with: problem) }
        guard isOnline, problem != .noConnection else {
            clear(id, phase: .waitingForNetwork)
            // On a network without internet, nothing announces its return.
            if isOnline { scheduleLaunch(id, after: RestartPolicy.offlineDelay) }
            return
        }

        switch runtimes[id]?.policy.recordFailure(ranFor: duration) {
        case .retry(let delay):
            clear(id, phase: .retrying(at: dependencies.now().addingTimeInterval(delay)))
            scheduleLaunch(id, after: delay)
        case .giveUp, nil:
            switch problem {
            case .claudeTooSlow: fail(id, with: .claudeTooSlow)
            case .other(let message): fail(id, with: .repeatedFailures(lastMessage: message))
            default: fail(id, with: .repeatedFailures(lastMessage: nil))
            }
        }
    }

    private func scheduleLaunch(_ id: UUID, after delay: TimeInterval) {
        let sleep = dependencies.sleep
        runtimes[id]?.retry = Task { [weak self] in
            guard (try? await sleep(delay)) != nil, !Task.isCancelled else { return }
            self?.runtimes[id]?.retry = nil
            await self?.launch(id)
        }
    }

    private func abandon(_ id: UUID, for problem: ServerProblem) {
        Task {
            await shutDown(id, endingIn: .stopped)
            if state(of: id).phase == .stopped { fail(id, with: problem) }
        }
    }

    private func fail(_ id: UUID, with problem: ServerProblem) {
        clear(id, phase: .failed(problem))
        if let folder = folder(id) { onProblem(folder, problem) }
    }

    // MARK: - Sessions and memory

    /// Groups bursts: starting one session forks many processes.
    private func scheduleRefresh(_ id: UUID) {
        guard runtimes[id]?.refresh == nil else { return }
        let sleep = dependencies.sleep
        runtimes[id]?.refresh = Task { [weak self] in
            try? await sleep(1)
            guard !Task.isCancelled else { return }
            self?.runtimes[id]?.refresh = nil
            self?.refresh(id)
        }
    }

    public func refresh(_ id: UUID) {
        guard let pid = state(of: id).pid, state(of: id).phase.isUp else { return }
        let inspector = dependencies.inspector
        let known = Dictionary(state(of: id).sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sessions = inspector.sessions(ofServer: pid).sorted { $0.startedAt < $1.startedAt }.map { process in
            let previous = known[process.sessionID].flatMap { $0.pid == process.pid ? $0 : nil }
            return Session(
                id: process.sessionID, pid: process.pid, startedAt: process.startedAt,
                name: previous?.name, isIdle: previous?.isIdle, memory: inspector.memory(ofTree: process.pid))
        }
        for session in sessions where known[session.id] == nil {
            record(.sessionStarted, folder: id, session: session.id)
            runtimes[id]?.lastActivity = dependencies.now()
            onSessionStarted()
        }
        let memory = inspector.memory(ofTree: pid)
        if sessions != state(of: id).sessions { states[id]?.sessions = sessions }
        if memory != state(of: id).memory { states[id]?.memory = memory }
    }

    /// Refreshes the sessions of every folder, including their names.
    public func refreshAll() async {
        for folder in runningFolders { refresh(folder.id) }
        guard sessionCount > 0 else { return }
        await readSessionList()
    }

    /// Refreshes everything the panel shows. Returns whether `claude` could be asked.
    @discardableResult
    public func refreshPanel() async -> Bool {
        for folder in runningFolders { refresh(folder.id) }
        guard let listed = await readSessionList() else { return installation != nil }
        let inspector = dependencies.inspector
        // Read again: a session of ours may have started since.
        let ours = Set(states.values.compactMap(\.pid).flatMap { inspector.sessions(ofServer: $0) }.map(\.pid))
        let others = listed.filter { !ours.contains($0.pid) }.map { session in
            var session = session
            session.memory = inspector.memory(ofTree: session.pid)
            return session
        }
        if others != otherSessions { otherSessions = others }
        return true
    }

    @discardableResult
    private func readSessionList() async -> [ListedSession]? {
        if installation == nil {
            installation = try? await dependencies.claude.installation(customPath: config.claudePath)
        }
        guard let installation else { return nil }
        let listed = await dependencies.claude.sessions(using: installation)
        let details = Dictionary((listed ?? []).map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })
        for id in states.keys {
            for index in state(of: id).sessions.indices {
                let detail = details[state(of: id).sessions[index].pid]
                if let name = detail?.name { states[id]?.sessions[index].name = name }
                // An old answer would be a guess, and an idle session can be ended.
                if state(of: id).sessions[index].isIdle != detail?.isIdle {
                    states[id]?.sessions[index].isIdle = detail?.isIdle
                }
            }
        }
        return listed
    }

    /// Ends one session. A message sent from the phone brings it back.
    public func endSession(_ session: Session, in id: UUID) {
        // Look again first: macOS may have given this process number to something else.
        guard let server = state(of: id).pid,
            dependencies.inspector.sessions(ofServer: server).contains(where: {
                $0.pid == session.pid && $0.sessionID == session.id
            })
        else { return }
        dependencies.terminate(session.pid)
        scheduleRefresh(id)
    }

    /// A server opens one session as it starts, with its own copy of every local MCP server: often
    /// hundreds of megabytes. Ending it while nobody uses it frees them, and a message starts it again.
    /// `--no-create-session-in-dir` would be simpler, but then no session survives a restart.
    private func releaseFirstSession(_ id: UUID) {
        let (sleep, inspector) = (dependencies.sleep, dependencies.inspector)
        runtimes[id]?.release = Task { [weak self] in
            for _ in 0..<Self.releaseAttempts {
                guard (try? await sleep(Self.releaseDelay)) != nil, !Task.isCancelled, let self else { return }
                self.refresh(id)
                guard let pid = self.state(of: id).sessions.first?.pid else { continue }
                let before = inspector.processorTime(ofTree: pid)
                await self.refreshAll()
                guard !Task.isCancelled else { return }
                let sessions = self.state(of: id).sessions
                // Its activity is still unknown: look again.
                guard let first = sessions.first, first.pid == pid, let isIdle = first.isIdle else { continue }
                guard isIdle, sessions.count == 1 else { return }
                // A message may have come since the answer, or its MCP servers are still starting.
                guard inspector.processorTime(ofTree: pid) - before < Self.workingProcessorTime else { continue }
                self.endSession(first, in: id)
                return
            }
        }
    }

    // MARK: - Slow periodic work

    /// Runs every few minutes, only while a server is up.
    public func heartbeat() async {
        await refreshAll()
        await dependencies.history.append(
            HistoryEvent(date: dependencies.now(), kind: .memory, memory: totalMemory))
        for folder in runningFolders {
            try? dependencies.paths.logFile(for: folder.id).trimWhileRunning()
            await stopIfIdle(folder)
        }
    }

    private func stopIfIdle(_ folder: FolderConfig) async {
        guard folder.stopsWhenIdle, config.command.idleMinutes > 0, let pid = state(of: folder.id).pid else { return }
        let processorTime = dependencies.inspector.processorTime(ofTree: pid)
        let used = processorTime - (runtimes[folder.id]?.lastProcessorTime ?? 0)
        let isBusy = state(of: folder.id).sessions.contains { $0.isIdle == false }
        runtimes[folder.id]?.lastProcessorTime = processorTime
        if isBusy || used > Self.idleProcessorTime {
            runtimes[folder.id]?.lastActivity = dependencies.now()
            return
        }
        let idleTime = dependencies.now().timeIntervalSince(runtimes[folder.id]?.lastActivity ?? dependencies.now())
        if idleTime >= Double(config.command.idleMinutes) * 60 { await stop(folder.id) }
    }

    // MARK: - Bookkeeping

    private func beginOperation(_ id: UUID) -> Int {
        var runtime = runtimes[id] ?? Runtime()
        runtime.generation += 1
        runtime.retry?.cancel()
        runtime.release?.cancel()
        runtime.refresh?.cancel()
        runtime.process?.cancel()
        runtime.log?.cancel()
        (runtime.retry, runtime.release, runtime.refresh, runtime.process, runtime.log) = (nil, nil, nil, nil, nil)
        runtimes[id] = runtime
        return runtime.generation
    }

    private func isCurrent(_ generation: Int, _ id: UUID) -> Bool {
        runtimes[id]?.generation == generation
    }

    private func clear(_ id: UUID, phase: ServerPhase) {
        var state = ServerState()
        state.phase = phase
        states[id] = state
    }

    private func record(_ kind: HistoryEvent.Kind, folder id: UUID, session: String? = nil) {
        let event = HistoryEvent(date: dependencies.now(), kind: kind, folder: folder(id)?.name, session: session)
        Task { [history = dependencies.history] in await history.append(event) }
    }

    #if DEBUG
        /// Shows invented states, for screenshots.
        public func showDemo(_ demo: [UUID: ServerState], others: [ListedSession]) {
            (states, otherSessions) = (demo, others)
        }
    #endif
}
