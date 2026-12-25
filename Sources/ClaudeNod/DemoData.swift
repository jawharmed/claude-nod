#if DEBUG
    import AppKit
    import NodCore

    /// Invented folders and sessions for screenshots. Debug builds only: starts no process.
    @MainActor
    enum DemoData {
        static let isRequested = ProcessInfo.processInfo.environment["CLAUDE_NOD_DEMO"] != nil

        static func install(in model: AppModel) {
            let isDark = ProcessInfo.processInfo.environment["CLAUDE_NOD_APPEARANCE"] == "Dark"
            NSApp.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            let projects = FolderConfig(path: "/Users/you/Projects", isActive: true)
            let app = FolderConfig(path: "/Users/you/Projects/my-app", isActive: true)
            let server = FolderConfig(path: "/Users/you/Projects/my-server")
            model.manager.updateConfig { config in
                config.folders = [projects, app, server]
                config.hasFinishedSetup = true
                config.claudePath = "/Users/you/.local/bin/claude"
                config.preventsSleep = true
                config.command = CommandConfig(isEnabled: true, roots: ["/Users/you/Projects"])
                config.remote = RemoteHostConfig(isEnabled: true, host: "my-vps")
                config.service.isEnabled = true
                config.service.name = "Home server"
                config.service.url = "https://service.example/health"
                config.service.repository = "example/service"
            }
            model.manager.showDemo(
                [
                    projects.id: state(
                        minutes: 134, sessions: [("Plan the release", 95, 118), ("Review notes", 40, 96)]),
                    app.id: state(minutes: 48, sessions: [("Fix login", 12, 131)]),
                ],
                others: [
                    ListedSession(
                        pid: 1, name: "Update the docs", directory: "/Users/you/Projects/website",
                        startedAt: .now - 26 * 60, isIdle: false, memory: 214 * 1_048_576)
                ])
            model.remote.showDemo([
                ListedSession(
                    pid: 1, name: "Check the backups", directory: "/home/you/backups", startedAt: .now - 72 * 60,
                    isIdle: true)
            ])
            model.service.show(
                ServiceStatus(version: "1.0.8", isReachable: true, freshness: .upToDate, checkedAt: .now))
            Task {
                await fillHistory(model.history)
                try? await Task.sleep(for: .seconds(1))  // The menu bar places the icon.
                let environment = ProcessInfo.processInfo.environment
                open(environment["CLAUDE_NOD_DEMO"] ?? "", in: model)
                guard let file = environment["CLAUDE_NOD_SCREENSHOT"] else { return }
                try? await Task.sleep(for: .seconds(2))  // Charts and lists settle.
                do {
                    try saveScreenshot(to: URL(filePath: file))
                    exit(0)
                } catch {  // A click elsewhere closes the panel.
                    FileHandle.standardError.write(Data("No window to save. Try again without clicking.\n".utf8))
                    exit(1)
                }
            }
        }

        /// `panel`, the name of a window, or `tour` to open and close them all before measuring memory.
        /// `help:server` or `settings:remote` also chooses the page.
        private static func open(_ request: String, in model: AppModel) {
            let parts = request.split(separator: ":").map(String.init)
            let screen = parts.first ?? ""
            if parts.count > 1 {
                model.helpTopic = HelpTopic(rawValue: parts[1])
                model.settingsPane = SettingsPane(rawValue: parts[1])
            }
            if screen == "tour" {
                Task { await tour(model) }
            } else if let window = WindowPresenter.Kind(rawValue: screen) {
                model.windows.show(window)
            } else {
                model.showPanel()
            }
        }

        private static func tour(_ model: AppModel) async {
            for window in [WindowPresenter.Kind.dashboard, .settings, .help, .about] {
                model.windows.show(window)
                try? await Task.sleep(for: .seconds(2))
                model.windows.close(window)
            }
            model.showPanel()
            try? await Task.sleep(for: .seconds(2))
            model.closePanel()
        }

        /// The app draws its own window, so this needs no screen recording permission.
        private static func saveScreenshot(to file: URL) throws {
            let window = NSApp.windows.filter { $0.isVisible && $0.contentViewController != nil }
                .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
            guard let view = window?.contentView?.superview ?? window?.contentView,
                let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
            else { throw CocoaError(.fileWriteUnknown) }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(to: file)
        }

        private static func state(minutes: Double, sessions: [(String, Double, UInt64)]) -> ServerState {
            var state = ServerState()
            state.phase = .running
            state.startedAt = .now - minutes * 60
            state.sessions = sessions.enumerated().map { index, session in
                Session(
                    id: "session_example\(index)\(Int(minutes))", pid: 0, startedAt: .now - session.1 * 60,
                    name: session.0, isIdle: true, memory: session.2 * 1_048_576)
            }
            state.memory = 27 * 1_048_576 + state.sessions.reduce(0) { $0 + $1.memory }
            return state
        }

        private static func fillHistory(_ history: HistoryStore) async {
            try? await history.clear()
            let names = ["my-app", "Projects", "my-server"]
            for day in 0..<7 {
                let start = Calendar.current.startOfDay(for: .now) - Double(6 - day) * 86400 + 9 * 3600
                let hours = [3.0, 5, 2, 6, 4, 7, 5][day]
                await history.append(HistoryEvent(date: start, kind: .serverStarted, folder: "Projects"))
                for sample in stride(from: 0, to: hours * 3600, by: 600) {
                    let wave = UInt64(180 + 120 * abs(sin(sample / 2600 + Double(day))))
                    await history.append(
                        HistoryEvent(date: start + sample, kind: .memory, memory: wave * 1_048_576))
                }
                for index in 0..<(2 + day % 4) {
                    await history.append(
                        HistoryEvent(
                            date: start + Double(index) * 1500, kind: .sessionStarted,
                            folder: names[(index + day) % (index == 0 ? 1 : 3)], session: "\(day)-\(index)"))
                }
                await history.append(
                    HistoryEvent(date: start + hours * 3600, kind: .serverStopped, folder: "Projects"))
            }
        }
    }
#endif
