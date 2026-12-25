import AppKit

/// The few questions worth interrupting someone for.
@MainActor
enum Confirmation {
    enum QuitAnswer { case keepRunning, stopServers, cancel }

    static func quit() -> QuitAnswer {
        let alert = NSAlert()
        alert.messageText = String(localized: "Keep Remote Control running after you quit?")
        alert.informativeText = String(
            localized: """
                Your sessions can go on without Claude Nod. But nothing will relaunch a server that stops, \
                and your Mac can go to sleep.
                """)
        alert.addButton(withTitle: String(localized: "Keep Running"))
        alert.addButton(withTitle: String(localized: "Stop and Quit"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        switch run(alert) {
        case .alertFirstButtonReturn: return .keepRunning
        case .alertSecondButtonReturn: return .stopServers
        default: return .cancel
        }
    }

    static func stop(sessions: Int, isBusy: Bool) -> (isConfirmed: Bool, dontAskAgain: Bool) {
        let alert = NSAlert()
        alert.messageText =
            isBusy
            ? String(localized: "Claude is still working. Stop anyway?")
            : String(localized: "Stop \(sessions) sessions?")
        alert.informativeText = String(
            localized: """
                Sessions stop answering on your phone. Start the same folder again within about 4 hours \
                to get them back.
                """)
        alert.addButton(withTitle: String(localized: "Stop"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        if !isBusy {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = String(localized: "Don't ask when sessions are idle")
        }
        let isConfirmed = run(alert) == .alertFirstButtonReturn
        return (isConfirmed, isConfirmed && alert.suppressionButton?.state == .on && !isBusy)
    }

    static func restartBusy() -> Bool {
        let alert = NSAlert()
        alert.messageText = String(localized: "Claude is still working. Restart anyway?")
        alert.informativeText = String(
            localized: "The current task stops. Its session comes back, and you can ask Claude to go on.")
        alert.addButton(withTitle: String(localized: "Restart"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        return run(alert) == .alertFirstButtonReturn
    }

    static func endBusySession() -> Bool {
        let alert = NSAlert()
        alert.messageText = String(localized: "Claude is still working. End this session anyway?")
        alert.informativeText = String(
            localized: "The current task stops. A message from your phone brings the session back.")
        alert.addButton(withTitle: String(localized: "End Session"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        return run(alert) == .alertFirstButtonReturn
    }

    static func allowInSystemSettings() {
        showError(
            String(localized: "Allow Claude Nod in System Settings"),
            detail: String(localized: "macOS turned this login item off. Turn Claude Nod back on in Login Items."))
    }

    static func startMany(count: Int, memoryPerFolder: UInt64?) -> Bool {
        let alert = NSAlert()
        alert.messageText = String(localized: "Run \(count) folders at once?")
        let reason = String(localized: "Each folder runs its own server, and each session its own MCP servers.")
        let figure = memoryPerFolder.map { memory in
            String(
                localized: "Right now a folder uses about \(Format.memory(memory)), more while Claude works.")
        }
        alert.informativeText = [reason, figure].compactMap(\.self).joined(separator: " ")
        alert.addButton(withTitle: String(localized: "Start"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        return run(alert) == .alertFirstButtonReturn
    }

    static func eraseHistory() -> Bool {
        let alert = NSAlert()
        alert.messageText = String(localized: "Erase the history?")
        alert.informativeText = String(localized: "The dashboard starts over. This can't be undone.")
        alert.addButton(withTitle: String(localized: "Erase")).hasDestructiveAction = true
        alert.addButton(withTitle: String(localized: "Cancel"))
        return run(alert) == .alertFirstButtonReturn
    }

    static func showError(_ message: String, detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        _ = run(alert)
    }

    private static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        NSApp.activate()
        return alert.runModal()
    }
}
