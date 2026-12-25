import NodCore
import SwiftUI

struct CommandSettings: View {
    @Environment(AppModel.self) private var model
    @State private var isInstalled = CommandInstaller.isInstalled

    private var command: CommandConfig { model.manager.config.command }

    var body: some View {
        Section {
            Toggle(isOn: isEnabled) {
                Text("Allow the nod command")
                Text(
                    "From a session on your phone, ask Claude to open another project. Claude runs nod start, and the project appears in the app."
                )
            }
        }
        if command.isEnabled {
            Section("Allowed folders") {
                ForEach(command.roots, id: \.self) { root in
                    HStack {
                        Text(root).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Remove \(root)", systemImage: "minus.circle") { remove(root) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    }
                }
                Button("Allow a Folder…", systemImage: "plus", action: addRoot)
                Caption(
                    "nod can only open folders inside these. It can't approve a folder or change a permission mode.")
            }
            Section {
                Picker(selection: model.setting(\.command.idleMinutes)) {
                    ForEach([15, 30, 60, 120, 240], id: \.self) { minutes in
                        Text(Duration.seconds(minutes * 60), format: .units(allowed: [.hours, .minutes], width: .wide))
                            .tag(minutes)
                    }
                    Text("Never").tag(0)
                } label: {
                    Text("Stop when idle for")
                    Text("Only applies to folders opened by nod.")
                }
            }
            Section {
                LabeledContent("Command") {
                    Text(isInstalled ? "~/.local/bin/nod" : String(localized: "Not installed"))
                        .textSelection(.enabled)
                }
                Button(isInstalled ? "Remove Command" : "Install Command", action: toggleInstallation)
            }
        }
    }

    private var isEnabled: Binding<Bool> {
        Binding(
            get: { command.isEnabled },
            set: { isOn in
                model.manager.updateConfig { $0.command.isEnabled = isOn }
                if isOn != isInstalled { toggleInstallation() }
            }
        )
    }

    private func addRoot() {
        guard let url = FolderPicker.choose(), let path = FolderPolicy.realPath(url.path) else { return }
        guard !command.roots.contains(path) else { return }
        guard !FolderPolicy.isTooBroad(path) else {
            Confirmation.showError(
                String(localized: "This folder is too broad."),
                detail: String(localized: "Choose the folder that holds your projects, not your whole home folder."))
            return
        }
        model.manager.updateConfig { $0.command.roots.append(path) }
    }

    private func remove(_ root: String) {
        model.manager.updateConfig { $0.command.roots.removeAll { $0 == root } }
    }

    private func toggleInstallation() {
        do {
            if isInstalled { try CommandInstaller.uninstall() } else { try CommandInstaller.install() }
        } catch {
            Confirmation.showError(
                String(localized: "The nod command couldn't be changed in ~/.local/bin."),
                detail: error.localizedDescription)
        }
        isInstalled = CommandInstaller.isInstalled
    }
}
