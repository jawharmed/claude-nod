import AppKit
import SwiftUI

struct PrivacySettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("Protect your account") {
            Caption(
                "Anyone who can use your Claude account can act on this Mac through Remote Control. Turn on “Require trusted devices” in your Claude account."
            )
            Link("Open Claude Account Settings", destination: Links.trustedDevices)
        }
        Section("Notifications on your phone") {
            Caption(
                "Claude Code sends them, and the choice is saved in your account, so Claude Nod can't show it here. To check it, run /config in Claude Code and look for “Push when actions required”."
            )
        }
        Section("On this Mac") {
            Caption(
                "Claude Nod collects nothing and stores no password or key. It only uses the network for the monitored service and the sessions of a server, if you turn them on."
            )
            HStack {
                Button("Show Logs", action: showLogs)
                Button("Erase History…", role: .destructive, action: eraseHistory)
            }
        }
    }

    private func showLogs() { NSWorkspace.shared.open(model.paths.logs) }

    private func eraseHistory() {
        guard Confirmation.eraseHistory() else { return }
        Task { try? await model.history.clear() }
    }
}
