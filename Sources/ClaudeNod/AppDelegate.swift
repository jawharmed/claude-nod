import AppKit
import NodCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isAlreadyRunning else {
            NSApp.terminate(nil)
            return
        }
        let model = AppModel(paths: .standard())
        self.model = model
        NSApp.mainMenu = MainMenu.make(target: self)
        statusItem = StatusItemController(model: model)
        model.start()
        if !model.manager.config.hasFinishedSetup { model.windows.show(.welcome) }
    }

    /// Opening the app again from Finder shows its panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { statusItem?.showPanel() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model, !model.manager.engagedFolders.isEmpty, !isSessionEnding else { return .terminateNow }
        switch Confirmation.quit() {
        case .keepRunning: return .terminateNow
        case .cancel: return .terminateCancel
        case .stopServers:
            Task {
                await model.manager.stopAll()
                sender.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.stopListening()
    }

    /// macOS gives a reason only when it logs out, restarts or shuts down. A question would block it.
    private var isSessionEnding: Bool {
        NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: kAEQuitReason) != nil
    }

    /// Two copies would relaunch the same servers. A development copy has its own.
    private var isAlreadyRunning: Bool {
        guard ProcessInfo.processInfo.environment[AppPaths.overrideVariable] == nil else { return false }
        guard let identifier = Bundle.main.bundleIdentifier else { return false }
        return NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .contains { $0 != .current && !$0.isTerminated }
    }

    @objc func showSettings() { model?.windows.show(.settings) }
    @objc func showDashboard() { model?.windows.show(.dashboard) }
    @objc func showHelp() { model?.windows.show(.help) }
    @objc func showAbout() { model?.windows.show(.about) }
}
