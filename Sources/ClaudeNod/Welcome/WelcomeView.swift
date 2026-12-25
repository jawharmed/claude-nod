import AppKit
import NodCore
import SwiftUI

/// First launch: one decision, then the panel takes over.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var folder: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome to Claude Nod").font(.title)
                    Text("Start Claude Code on this Mac from your phone, without a terminal.")
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Where are your projects?").font(.headline)
                Text("Claude will work in this folder. You can add others later.")
                    .foregroundStyle(.secondary)
                HStack {
                    Text(folder?.path ?? String(localized: "No folder chosen"))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(folder == nil ? .secondary : .primary)
                    Spacer()
                    Button("Choose…", action: chooseFolder)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Label("Protect your Claude account", systemImage: "lock.shield").font(.headline)
                Text("Anyone who can use it can act on this Mac. Turn on “Require trusted devices” in your account.")
                    .foregroundStyle(.secondary)
                Link("Open Claude Account Settings", destination: Links.trustedDevices)
            }
            HStack {
                Spacer()
                Button("Start", action: finish)
                    .keyboardShortcut(.defaultAction)
                    .disabled(folder == nil)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(28)
        .frame(width: 500)
    }

    private func chooseFolder() {
        folder = FolderPicker.choose() ?? folder
    }

    private func finish() {
        guard let folder else { return }
        let added = model.manager.addFolder(path: folder.path)
        model.manager.updateConfig { $0.hasFinishedSetup = true }
        model.windows.close(.welcome) { [model] in model.showPanel() }
        Task { await model.manager.start(added.id) }
    }
}
