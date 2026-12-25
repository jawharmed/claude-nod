import AppKit
import NodCore
import Observation

/// Connects the servers to the Mac: storage, network, power, notifications and windows.
@MainActor
@Observable
final class AppModel {
    let paths: AppPaths
    let manager: ServerManager
    let history: HistoryStore
    let service = ServiceMonitor()
    let remote = RemoteSessions()
    @ObservationIgnored private(set) lazy var windows = WindowPresenter(model: self)
    /// Set by the status item.
    @ObservationIgnored var closePanel: () -> Void = {}
    @ObservationIgnored var isPanelOpen: () -> Bool = { false }

    @ObservationIgnored private let store: ConfigStore
    @ObservationIgnored private let sleepGuard = SleepGuard()
    @ObservationIgnored private let notifier = Notifier()
    @ObservationIgnored private var system: SystemMonitor?
    @ObservationIgnored private var heartbeat: Timer?
    /// Questions the user is answering in a terminal.
    var openQuestions: [TerminalQuestion: Task<Void, Never>] = [:]
    private(set) var isRestarting = false
    var settingsPane: SettingsPane? = .general
    var helpTopic: HelpTopic? = .gettingStarted
    @ObservationIgnored private var controlServer: ControlServer?

    /// Often enough for the memory chart, rare enough to cost nothing.
    private static let heartbeatInterval: TimeInterval = 5 * 60

    init(paths: AppPaths) {
        self.paths = paths
        try? paths.prepare()
        store = ConfigStore(file: paths.config)
        history = HistoryStore(file: paths.history)
        manager = ServerManager(
            config: store.load(), dependencies: .init(paths: paths, history: history))
    }

    func start() {
        #if DEBUG
            if DemoData.isRequested {
                DemoData.install(in: self)
                return
            }
        #endif
        manager.onConfigChange = { [weak self] config in self?.configDidChange(config) }
        manager.onProblem = { [weak self] folder, problem in self?.report(problem, in: folder) }
        notifier.onOpen = { [weak self] in self?.showPanel() }
        let system = SystemMonitor()
        self.system = system
        system.onNetworkChange = { [weak self] isOnline in
            Task { await self?.manager.networkDidChange(isOnline: isOnline) }
        }
        system.onWake = { [weak self] in Task { await self?.manager.systemDidWake() } }
        system.onPowerChange = { [weak self] in self?.applyPowerPlan() }
        system.start()
        observeServers()
        updateControlServer()
        service.configure(manager.config.service)
        remote.configure(manager.config.remote)
        Task {
            await manager.setPausedOnBattery(powerPlan.pausesServers)
            await manager.resume()
        }
    }

    func stopListening() {
        controlServer?.stop()
        controlServer = nil
    }

    var showPanel: () -> Void = {}

    func showSettings(_ pane: SettingsPane) {
        settingsPane = pane
        windows.show(.settings)
    }

    func showHelp(_ topic: HelpTopic) {
        helpTopic = topic
        windows.show(.help)
    }

    // MARK: - Reactions

    private func configDidChange(_ config: AppConfig) {
        do {
            try store.save(config)
        } catch {
            Confirmation.showError(
                String(localized: "Your settings couldn't be saved."), detail: error.localizedDescription)
        }
        updateControlServer()
        service.configure(config.service)
        remote.configure(config.remote)
        applyPowerPlan()
    }

    private func report(_ problem: ServerProblem, in folder: FolderConfig) {
        guard !isPanelOpen() else { return }  // The panel already shows it.
        notifier.notify(problem, in: folder)
    }

    /// Runs again each time the set of running servers changes.
    private func observeServers() {
        withObservationTracking {
            _ = manager.runningFolders.count
            _ = manager.engagedFolders.count
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeServers() }
        }
        applyPowerPlan()
        updateHeartbeat()
    }

    private var powerPlan: PowerPlan {
        PowerPlan(
            policy: manager.config.batteryPolicy, preventsSleep: manager.config.preventsSleep,
            isOnBattery: SystemMonitor.isOnBattery, hasRunningServer: !manager.runningFolders.isEmpty)
    }

    private func applyPowerPlan() {
        let plan = powerPlan
        sleepGuard.setActive(plan.holdsSleepAssertion)
        if plan.pausesServers != manager.isPausedOnBattery {
            Task { await manager.setPausedOnBattery(plan.pausesServers) }
        }
    }

    private func updateHeartbeat() {
        guard !manager.runningFolders.isEmpty else {
            heartbeat?.invalidate()
            heartbeat = nil
            return
        }
        guard heartbeat == nil else { return }
        let timer = Timer(timeInterval: Self.heartbeatInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.manager.heartbeat() }
        }
        timer.tolerance = Self.heartbeatInterval / 5
        RunLoop.main.add(timer, forMode: .common)
        heartbeat = timer
    }

    private func updateControlServer() {
        guard manager.config.command.isEnabled else {
            stopListening()
            return
        }
        guard controlServer == nil else { return }
        controlServer = try? ControlServer(socket: paths.controlSocket) { [weak manager] request in
            await manager?.handle(request)
                ?? ControlResponse(succeeded: false, message: "Claude Nod is quitting.")
        }
    }

    // MARK: - Actions that need a question first

    func stop(_ folder: FolderConfig) {
        closePanelIfConfirming(sessions: manager.state(of: folder.id).sessions) {
            await self.manager.stop(folder.id)
        }
    }

    func stopAll() {
        closePanelIfConfirming(sessions: manager.states.values.flatMap(\.sessions)) {
            await self.manager.stopAll()
        }
    }

    func restart(_ folder: FolderConfig) {
        restart([folder.id]) { await self.manager.restart(folder.id) }
    }

    func restartAll() {
        restart(manager.config.folders.map(\.id)) { await self.manager.restartAll() }
    }

    private func restart(_ folders: [FolderConfig.ID], _ action: @escaping () async -> Void) {
        guard !isRestarting else { return }
        isRestarting = true
        Task {
            defer { isRestarting = false }
            await manager.refreshAll()
            if confirmsRestart(of: folders.flatMap { manager.state(of: $0).sessions }) { await action() }
        }
    }

    /// Returns whether the session ends.
    func end(_ session: Session, in folder: FolderConfig) -> Bool {
        if session.isIdle == false {
            closePanel()
            guard Confirmation.endBusySession() else { return false }
        }
        manager.endSession(session, in: folder.id)
        return true
    }

    /// Idle sessions come back by themselves, so only unfinished work deserves a question.
    private func confirmsRestart(of sessions: [Session]) -> Bool {
        guard sessions.contains(where: { $0.isIdle == false }) else { return true }
        closePanel()
        return Confirmation.restartBusy()
    }

    private func closePanelIfConfirming(sessions: [Session], _ action: @escaping () async -> Void) {
        let isBusy = sessions.contains { $0.isIdle == false }
        let isUnknown = sessions.contains { $0.isIdle == nil }
        if !sessions.isEmpty, isBusy || isUnknown || !manager.config.skipsIdleStopConfirmation {
            closePanel()
            let answer = Confirmation.stop(sessions: sessions.count, isBusy: isBusy)
            if answer.dontAskAgain { manager.updateConfig { $0.skipsIdleStopConfirmation = true } }
            guard answer.isConfirmed else { return }
        }
        Task { await action() }
    }

    func toggle(_ folder: FolderConfig) {
        if manager.state(of: folder.id).phase.isEngaged {
            stop(folder)
        } else {
            guard confirmsManyFolders() else { return }
            openQuestions.removeValue(forKey: .approval(folder.id))?.cancel()
            Task { await manager.start(folder.id) }
        }
    }

    private func confirmsManyFolders() -> Bool {
        let count = manager.engagedFolders.count + 1
        guard count > AppConfig.manyFoldersThreshold else { return true }
        closePanel()
        let running = UInt64(manager.runningFolders.count)
        let perFolder = running > 0 ? manager.totalMemory / running : nil
        return Confirmation.startMany(count: count, memoryPerFolder: perFolder)
    }

    func addFolder() {
        closePanel()
        guard let url = FolderPicker.choose() else { return }
        let folder = manager.addFolder(path: url.path)
        toggleIfStopped(folder)
    }

    private func toggleIfStopped(_ folder: FolderConfig) {
        if !manager.state(of: folder.id).phase.isEngaged { toggle(folder) }
    }

    func showLog(of folder: FolderConfig) {
        closePanel()
        let log = paths.logFile(for: folder.id).url
        if FileManager.default.fileExists(atPath: log.path) {
            NSWorkspace.shared.open(log)
        } else {
            NSWorkspace.shared.open(paths.logs)
        }
    }
}
