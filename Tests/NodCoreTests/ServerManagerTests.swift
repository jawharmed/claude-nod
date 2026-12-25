import Foundation
import Testing

@testable import NodCore

private let temporaryPID: Int32 = 4242

/// Plays launchd: a started server gets a process number and writes `output` to its log.
private actor FakeLaunch: LaunchControl {
    private(set) var starts = 0
    private(set) var loaded: Set<String> = []
    private var running: Set<String> = []
    private var logs: [String: String] = [:]
    var output = "Connected · https://claude.ai/code/session_1\n"
    var exitsCleanly = false
    private var exitsAtOnce = false
    private var held: Operation?
    private(set) var waiting: Operation?

    enum Operation { case load, unload }

    /// Makes the next operation last until `release`.
    func hold(_ operation: Operation) { held = operation }
    func release() { (held, waiting) = (nil, nil) }

    private func waitIfHeld(_ operation: Operation) async {
        guard held == operation else { return }
        waiting = operation
        while held == operation { try? await Task.sleep(for: .milliseconds(5)) }
    }

    func setOutput(_ text: String) { output = text }
    /// Prints `text`, then exits before anyone can watch it.
    func failAtOnce(printing text: String) { (output, exitsAtOnce) = (text, true) }
    func setExitsCleanly() { exitsCleanly = true }

    func load(_ propertyList: URL) async throws {
        await waitIfHeld(.load)
        let contents =
            try PropertyListSerialization.propertyList(from: Data(contentsOf: propertyList), format: nil)
            as? [String: Any]
        let label = contents?["Label"] as? String ?? ""
        loaded.insert(label)
        logs[label] = contents?["StandardOutPath"] as? String
    }

    func start(_ label: String) async throws {
        starts += 1
        if !exitsAtOnce { running.insert(label) }
        guard let log = logs[label], let handle = FileHandle(forWritingAtPath: log) else { return }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(output.utf8))
        try handle.close()
    }

    func unload(_ label: String) async throws {
        await waitIfHeld(.unload)
        loaded.remove(label)
        running.remove(label)
    }

    func status(_ label: String) async -> LaunchStatus? {
        guard loaded.contains(label) else { return nil }
        return LaunchStatus(pid: running.contains(label) ? temporaryPID : nil, lastExitWasClean: exitsCleanly)
    }

    func crash() { running.removeAll() }
    func adopt(_ label: String) {
        loaded.insert(label)
        running.insert(label)
    }
}

private final class FakeInspector: ProcessInspecting, @unchecked Sendable {
    var otherServers: [ServerProcess] = []
    var processorTime: TimeInterval = 0

    func remoteControlServers() -> [ServerProcess] { otherServers }
    func sessions(ofServer pid: Int32) -> [SessionProcess] {
        [SessionProcess(pid: 4243, sessionID: "session_1", startedAt: .distantPast)]
    }
    func memory(ofTree pid: Int32) -> UInt64 { 1024 }
    func processorTime(ofTree pid: Int32) -> TimeInterval { processorTime }
    func startDate(of pid: Int32) -> Date? { nil }
}

@MainActor
private final class FakeObserver: ProcessObserving {
    private final class Token: ObservationToken {
        let onCancel: @MainActor () -> Void
        init(onCancel: @escaping @MainActor () -> Void) { self.onCancel = onCancel }
        func cancel() { onCancel() }
    }

    private var onExit: (@MainActor () -> Void)?

    func observe(
        pid: Int32, onFork: @escaping @MainActor () -> Void, onExit: @escaping @MainActor () -> Void
    ) -> any ObservationToken {
        self.onExit = onExit
        return Token { [weak self] in self?.onExit = nil }
    }

    var isObserving: Bool { onExit != nil }
    func exit() { onExit?() }
}

private struct FakeClaude: ClaudeProviding {
    var problem: ServerProblem?
    var isIdle: Bool? = true
    var others: [ListedSession] = []

    func installation(customPath: String?) async throws(ServerProblem) -> ClaudeInstallation {
        if let problem { throw problem }
        return ClaudeInstallation(path: "/fake/claude", version: "2.1.357", environment: [:])
    }

    func sessions(using installation: ClaudeInstallation) async -> [ListedSession]? {
        [ListedSession(pid: 4243, name: "Fix login", isIdle: isIdle)] + others
    }
}

/// Records the processes to end, instead of ending a real one that has the same number.
private actor FakeTerminator {
    private(set) var ended: [Int32] = []
    func end(_ pid: Int32) { ended.append(pid) }
}

/// Time only moves when a test says so. Short waits return at once; long ones wait for `advance`.
@MainActor
private final class TestClock {
    var now = Date(timeIntervalSince1970: 1_000_000)
    func advance(_ seconds: TimeInterval) { now += seconds }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ServerManagerTests {
    private let temporary: TemporaryFolder
    private let launch = FakeLaunch()
    private let inspector = FakeInspector()
    private let observer = FakeObserver()
    private let clock = TestClock()
    private let terminator = FakeTerminator()
    private let paths: AppPaths
    private let folder: FolderConfig

    init() throws {
        temporary = try TemporaryFolder()
        paths = AppPaths(
            support: temporary.url.appending(path: "support"), logs: temporary.url.appending(path: "logs"),
            launchAgents: temporary.url.appending(path: "agents"))
        try paths.prepare()
        folder = FolderConfig(path: try temporary.makeFolder("projects/my-app"))
    }

    private func makeManager(
        claude: FakeClaude = FakeClaude(), change: (inout AppConfig) -> Void = { _ in }
    ) -> ServerManager {
        var config = AppConfig()
        config.folders = [folder]
        change(&config)
        return ServerManager(
            config: config,
            dependencies: .init(
                paths: paths, launch: launch, inspector: inspector, observer: observer, claude: claude,
                now: { [clock] in clock.now }, sleep: { _ in await Task.yield() },
                terminate: { [terminator] pid in Task { await terminator.end(pid) } }))
    }

    private func phase(_ manager: ServerManager) -> ServerPhase { manager.state(of: folder.id).phase }

    @Test func startsThenStopsCleanly() async {
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(await waitUntil { phase(manager) == .running })
        #expect(await waitUntil { manager.state(of: folder.id).sessions.count == 1 })
        #expect(manager.config.folders[0].isActive)

        await manager.stop(folder.id)
        #expect(phase(manager) == .stopped)
        #expect(!manager.config.folders[0].isActive)
        #expect(await launch.loaded.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: paths.agentFile(for: folder.id).path))
    }

    @Test func sessionsFromATerminalAreListedApartFromOurs() async {
        let terminal = ListedSession(pid: 77, name: "In a terminal", isIdle: false)
        let manager = makeManager(claude: FakeClaude(others: [terminal]))
        await manager.start(folder.id)
        #expect(await waitUntil { manager.state(of: folder.id).sessions.count == 1 })
        await manager.refreshPanel()
        #expect(manager.otherSessions.map(\.pid) == [77])
        #expect(manager.otherSessions.first?.memory == 1024)
        #expect(manager.state(of: folder.id).sessions.map(\.name) == ["Fix login"])
    }

    private func waitUntilLaunchd(waitsOn operation: FakeLaunch.Operation) async -> Bool {
        for _ in 0..<500 {
            if await launch.waiting == operation { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    @Test func aStopDuringAStartLeavesNoServerBehind() async {
        await launch.hold(.load)
        let manager = makeManager()
        let start = Task { await manager.start(folder.id) }
        #expect(await waitUntilLaunchd(waitsOn: .load))
        let stop = Task { await manager.stop(folder.id) }
        #expect(await waitUntil { phase(manager) == .stopping })
        await launch.release()
        await start.value
        await stop.value
        #expect(phase(manager) == .stopped)
        #expect(await launch.loaded.isEmpty)
    }

    @Test func refusesALinkPutInPlaceOfTheFolder() async throws {
        let elsewhere = try temporary.makeFolder("elsewhere")
        try FileManager.default.removeItem(atPath: folder.path)
        try FileManager.default.createSymbolicLink(atPath: folder.path, withDestinationPath: elsewhere)
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(phase(manager) == .failed(.folderMissing))
        #expect(await launch.starts == 0)
    }

    @Test func aSlowMacGetsMoreTriesBeforeAnError() async {
        let manager = makeManager(claude: FakeClaude(problem: .claudeTooSlow))
        var reported = 0
        manager.onProblem = { _, _ in reported += 1 }
        await manager.start(folder.id)
        #expect(phase(manager) != .failed(.claudeTooSlow))
        #expect(await waitUntil { phase(manager) == .failed(.claudeTooSlow) })
        #expect(reported == 1)
    }

    @Test func refusesASecondServerInTheSameFolder() async throws {
        let link = temporary.url.appending(path: "link").path
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: folder.path)
        inspector.otherServers = [ServerProcess(pid: 99, directory: link)]
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(phase(manager) == .failed(.alreadyRunning(pid: 99)))
        #expect(await launch.starts == 0)
    }

    @Test func relaunchesAfterCrashesThenAsksForHelp() async {
        await launch.setOutput("Error: something broke\n")
        let manager = makeManager()
        var reported: [ServerProblem] = []
        manager.onProblem = { reported.append($1) }
        await manager.start(folder.id)
        for attempt in 1...RestartPolicy.delays.count {
            await launch.crash()
            observer.exit()
            #expect(await waitUntilStarts(attempt + 1))
        }
        #expect(reported.isEmpty)
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .failed(.repeatedFailures(lastMessage: "something broke")) })
        #expect(reported.count == 1)
    }

    private func waitUntilStarts(_ count: Int) async -> Bool {
        for _ in 0..<500 {
            if await launch.starts == count, observer.isObserving { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    @Test func neverRetriesAnUntrustedFolder() async {
        await launch.setOutput("Error: Workspace not trusted. Please run `claude` first.\n")
        let manager = makeManager()
        await manager.start(folder.id)
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .failed(.folderNotTrusted) })
        await manager.networkDidChange(isOnline: false)
        await manager.networkDidChange(isOnline: true)
        #expect(await launch.starts == 1)
    }

    @Test func waitsForTheNetworkInsteadOfCountingFailures() async {
        let manager = makeManager()
        await manager.start(folder.id)
        await manager.networkDidChange(isOnline: false)
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .waitingForNetwork })

        await manager.networkDidChange(isOnline: true)
        #expect(await waitUntil { phase(manager) == .running })
    }

    @Test func keepsTryingWhenTheNetworkHasNoInternet() async {
        await launch.setOutput("Error: Server unreachable for 11 minutes, giving up.\n")
        let manager = makeManager()
        await manager.start(folder.id)
        for attempt in 1...(RestartPolicy.delays.count + 2) {
            await launch.crash()
            observer.exit()
            #expect(await waitUntilStarts(attempt + 1))
        }
        await launch.setOutput("Ready\n")
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .running })
    }

    @Test func pausesOnBatteryAndComesBack() async {
        let manager = makeManager()
        await manager.start(folder.id)
        await manager.setPausedOnBattery(true)
        #expect(phase(manager) == .pausedOnBattery)
        await manager.setPausedOnBattery(false)
        #expect(await waitUntil { phase(manager) == .running })
    }

    @Test func comesBackWhenTheChargerReturnsDuringThePause() async {
        let manager = makeManager()
        await manager.start(folder.id)
        await launch.hold(.unload)
        let pause = Task { await manager.setPausedOnBattery(true) }
        #expect(await waitUntilLaunchd(waitsOn: .unload))
        await manager.setPausedOnBattery(false)
        await launch.release()
        await pause.value
        #expect(await waitUntil { phase(manager) == .running })
    }

    @Test func pausesServersFoundRunningOnBattery() async {
        await launch.adopt(paths.label(for: folder.id))
        let manager = makeManager()
        await manager.setPausedOnBattery(true)
        await manager.resume()
        #expect(phase(manager) == .pausedOnBattery)
        #expect(await launch.loaded.isEmpty)
    }

    @Test func showsAConnectionThatCameBack() async {
        await launch.setOutput("Ready\nReconnecting · retrying in 65.8s\n")
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(await waitUntil { phase(manager) == .reconnecting })
        manager.consume(["[2026-01-05T09:11:00.538Z] Reconnected after 1m 6s"], for: folder.id)
        #expect(phase(manager) == .running)
    }

    @Test func takesBackAServerThatOutlivedTheApp() async throws {
        await launch.adopt(paths.label(for: folder.id))
        let log = paths.logFile(for: folder.id).url
        try Data(
            """
            Error: Workspace not trusted.
            Code anywhere with the Claude mobile app or https://claude.ai/code?environment=env_1
            Connected · https://claude.ai/code/session_1

            """.utf8
        ).write(to: log)
        let manager = makeManager()
        await manager.resume()
        #expect(phase(manager) == .running)
        #expect(manager.state(of: folder.id).environmentURL != nil)
        #expect(await launch.starts == 0)

        // An error from an earlier run must not explain a new crash.
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .running })
        #expect(await launch.starts == 1)
    }

    @Test func removesAgentsOfForgottenFolders() async throws {
        let forgotten = UUID()
        try Data().write(to: paths.agentFile(for: forgotten))
        let unrelated = paths.launchAgents.appending(path: "com.example.other.plist")
        try Data().write(to: unrelated)
        await makeManager().resume()
        #expect(!FileManager.default.fileExists(atPath: paths.agentFile(for: forgotten).path))
        #expect(FileManager.default.fileExists(atPath: unrelated.path))
    }

    @Test func aFinishedSingleSessionIsNotACrash() async {
        await launch.setExitsCleanly()
        let manager = makeManager { $0.folders[0].spawnMode = .singleSession }
        await manager.start(folder.id)
        await launch.crash()
        observer.exit()
        #expect(await waitUntil { phase(manager) == .stopped })
        #expect(await launch.starts == 1)
    }

    @Test func startBringsBackWhatStopTurnedOff() async throws {
        let second = FolderConfig(path: try temporary.makeFolder("projects/my-server"))
        let manager = makeManager { $0.folders.append(second) }
        await manager.start(second.id)
        await manager.stopAll()
        #expect(manager.engagedFolders.isEmpty)
        await manager.startAll()
        #expect(manager.engagedFolders.map(\.id) == [second.id])
    }

    // MARK: - Sessions on demand

    private func waitUntilASessionEnds(_ timeout: TimeInterval = 5) async -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        while await terminator.ended.isEmpty {
            if Date.now > deadline { return false }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return true
    }

    @Test func freesTheUnusedSessionOfANewServer() async {
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(await waitUntilASessionEnds())
        #expect(await terminator.ended == [4243])
        #expect(phase(manager) == .running)
    }

    @Test(arguments: [
        (isIdle: Optional(false), onDemand: true, mode: SpawnMode.sameDirectory),
        (isIdle: nil, onDemand: true, mode: .sameDirectory),
        (isIdle: true, onDemand: false, mode: .sameDirectory),
        (isIdle: true, onDemand: true, mode: .singleSession),
    ])
    func keepsASessionThatWorksOrMustStay(isIdle: Bool?, onDemand: Bool, mode: SpawnMode) async {
        let manager = makeManager(claude: FakeClaude(isIdle: isIdle)) {
            $0.startsSessionsOnDemand = onDemand
            $0.folders[0].spawnMode = mode
        }
        await manager.start(folder.id)
        #expect(await !waitUntilASessionEnds(0.3))
    }

    @Test func leavesSessionsAloneWhenTheAppComesBack() async {
        await launch.adopt(paths.label(for: folder.id))
        await makeManager().resume()
        #expect(await !waitUntilASessionEnds(0.3))
    }

    // MARK: - The nod command

    private func commandManager(claude: FakeClaude = FakeClaude()) -> ServerManager {
        let root = temporary.url.appending(path: "projects").path
        return makeManager(claude: claude) {
            $0.folders = []
            $0.command = CommandConfig(isEnabled: true, roots: [root], idleMinutes: 60)
        }
    }

    private func request(_ action: ControlRequest.Action, _ name: String? = nil) -> ControlRequest {
        ControlRequest(action: action, folder: name, directory: "/")
    }

    @Test func nodOpensAFolderWithSafeSettingsThenForgetsIt() async throws {
        let manager = commandManager()
        let started = await manager.handle(request(.start, "my-app"))
        #expect(started.succeeded)
        #expect(started.message.contains("https://claude.ai/code/session_1"))
        #expect(try #require(manager.config.folders.first).permissionMode == .manual)

        let stopped = await manager.handle(request(.stop, "my-app"))
        #expect(stopped.succeeded)
        #expect(manager.config.folders.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: paths.logs.path).isEmpty)
    }

    @Test func nodNeverInterruptsWork() async {
        let manager = commandManager(claude: FakeClaude(isIdle: false))
        _ = await manager.handle(request(.start, "my-app"))
        let answer = await manager.handle(request(.stop, "my-app"))
        #expect(!answer.succeeded)
        #expect(manager.runningFolders.count == 1)
    }

    @Test func nodKeepsTheSettingsOfAKnownFolder() async {
        let manager = commandManager()
        manager.updateConfig { config in
            config.folders = [FolderConfig(path: folder.path, permissionMode: .plan)]
        }
        _ = await manager.handle(request(.start, "my-app"))
        #expect(manager.config.folders.map(\.permissionMode) == [.plan])
        _ = await manager.handle(request(.stop, "my-app"))
        #expect(manager.config.folders.count == 1)
    }

    @Test func nodReportsWhatBlocksAStart() async {
        let answer = await commandManager(claude: FakeClaude(problem: .notSignedIn))
            .handle(request(.start, "my-app"))
        #expect(!answer.succeeded)
        #expect(answer.message.contains("signed out"))
    }

    @Test func nodWaitsForTheReasonOfAnImmediateFailure() async {
        await launch.failAtOnce(printing: "Error: Workspace not trusted. Please run `claude` first.\n")
        let answer = await commandManager().handle(request(.start, "my-app"))
        #expect(!answer.succeeded)
        #expect(answer.message.contains("doesn't trust this folder"))
    }

    @Test func nodStatusHidesFoldersOutsideTheRoots() async throws {
        let manager = commandManager()
        let hidden = FolderConfig(path: try temporary.makeFolder("elsewhere/secret-project"))
        manager.updateConfig { $0.folders = [hidden, folder] }
        let answer = await manager.handle(request(.status))
        #expect(answer.message == "my-app: stopped")
    }

    @Test func anIdleServerOpenedByNodStops() async {
        let manager = commandManager()
        _ = await manager.handle(request(.start, "my-app"))
        clock.advance(59 * 60)
        await manager.heartbeat()
        #expect(manager.config.folders.count == 1)

        // Processor time shows that a session worked since the last check.
        inspector.processorTime = 30
        clock.advance(5 * 60)
        await manager.heartbeat()
        #expect(manager.config.folders.count == 1)

        clock.advance(60 * 60)
        await manager.heartbeat()
        #expect(manager.config.folders.isEmpty)
    }

    @Test func aFavoriteNeverStopsByItself() async {
        let manager = makeManager()
        await manager.start(folder.id)
        #expect(await waitUntil { phase(manager) == .running })
        clock.advance(24 * 3600)
        await manager.heartbeat()
        #expect(phase(manager) == .running)
    }
}
