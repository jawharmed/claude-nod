import NodCore
import SwiftUI

struct FolderSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Caption("Each running folder uses its own server. Changes apply the next time a folder starts.")
            Button("Add Folder…", systemImage: "plus", action: model.addFolder)
        }
        ForEach(model.manager.config.folders) { folder in
            Section {
                FolderEditor(folder: binding(for: folder), state: model.manager.state(of: folder.id))
            } header: {
                Text(folder.name)
            }
        }
    }

    private func binding(for folder: FolderConfig) -> Binding<FolderConfig> {
        Binding(
            get: { model.manager.config.folders.first { $0.id == folder.id } ?? folder },
            set: { changed in
                model.manager.updateConfig { config in
                    guard let index = config.folders.firstIndex(where: { $0.id == changed.id }) else { return }
                    config.folders[index] = changed
                }
            }
        )
    }
}

private struct FolderEditor: View {
    @Environment(AppModel.self) private var model
    @Binding var folder: FolderConfig
    let state: ServerState

    var body: some View {
        LabeledContent("Path") {
            Text(folder.path)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
        Picker(selection: $folder.permissionMode) {
            ForEach(PermissionMode.allCases, id: \.self) { Text($0.title).tag($0) }
        } label: {
            Text("Claude asks before acting")
            Text(folder.permissionMode.explanation)
        }
        Picker("New sessions", selection: $folder.spawnMode) {
            ForEach(SpawnMode.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if folder.spawnMode != .singleSession {
            Stepper(value: $folder.capacity, in: FolderConfig.capacityRange) {
                LabeledContent("Sessions at most", value: folder.capacity, format: .number)
            }
        }
        TextField("Session name prefix", text: $folder.namePrefix, prompt: Text(folder.name))
        HStack {
            if state.phase.isEngaged {
                Button("Restart to Apply Changes") { model.restart(folder) }
            }
            Spacer()
            Button("Remove Folder", role: .destructive, action: remove)
                .disabled(state.phase.isEngaged)
        }
    }

    private func remove() { Task { await model.manager.removeFolder(folder.id) } }
}

extension PermissionMode {
    var title: LocalizedStringKey {
        switch self {
        case .manual: "Every time (recommended)"
        case .acceptEdits: "Except for file edits"
        case .plan: "Plan only"
        case .auto: "Automatic review"
        case .dontAsk: "Never, refuse instead"
        }
    }

    var explanation: LocalizedStringKey {
        switch self {
        case .manual: "You approve each command and file edit from your phone."
        case .acceptEdits: "Claude edits files in the folder without asking. It still asks before running commands."
        case .plan: "Claude reads and proposes a plan, but changes nothing until you agree."
        case .auto: "Claude Code reviews actions itself and blocks the risky ones. You see fewer questions."
        case .dontAsk: "Claude only does what your Claude Code rules already allow."
        }
    }
}

extension SpawnMode {
    var title: LocalizedStringKey {
        switch self {
        case .sameDirectory: "Work in the same folder"
        case .worktree: "Get their own git worktree"
        case .singleSession: "Not allowed (one session only)"
        }
    }
}
