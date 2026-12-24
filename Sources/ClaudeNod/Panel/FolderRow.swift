import AppKit
import NodCore
import SwiftUI

struct FolderRow: View {
    @Environment(AppModel.self) private var model
    let folder: FolderConfig
    let state: ServerState

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: state.phase.symbol)
                    .imageScale(.small)
                    .foregroundStyle(state.phase.color)
                    .accessibilityHidden(true)
                Text(folder.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(folder.path)
                Spacer()
                Text(status)
                    .foregroundStyle(.secondary)
                Button(isOn ? "Stop \(folder.name)" : "Start \(folder.name)", systemImage: "power", action: toggle)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(isOn ? .primary : .secondary)
                    .help(isOn ? "Stop" : "Start")
                    .disabled(state.phase == .stopping)
            }
            if case .failed(let problem) = state.phase {
                ProblemView(folder: folder, problem: problem)
            }
        }
        .contentShape(.rect)
        .contextMenu { FolderMenu(folder: folder, state: state) }
    }

    private var isOn: Bool { state.phase.isEngaged }

    private var status: String {
        state.phase.label ?? String(localized: "\(state.sessions.count) sessions")
    }

    private func toggle() { model.toggle(folder) }
}

private struct FolderMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let folder: FolderConfig
    let state: ServerState

    var body: some View {
        Button("Restart") { model.restart(folder) }
            .disabled(!state.phase.isEngaged)
        if let link = state.link {
            Button("Open in Claude") { openURL(link) }
        }
        Divider()
        Button("Show in Finder", action: showInFinder)
        Button("Show Log") { model.showLog(of: folder) }
        Divider()
        Button("Remove from List", role: .destructive, action: remove)
            .disabled(state.phase.isEngaged)
    }

    private func remove() { Task { await model.manager.removeFolder(folder.id) } }
    private func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting([folder.url]) }
}

private struct ProblemView: View {
    @Environment(AppModel.self) private var model
    let folder: FolderConfig
    let problem: ServerProblem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(problem.explanation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(problem.action.title) { model.perform(problem.action, for: folder) }
                Button("Show Log") { model.showLog(of: folder) }
            }
            .controlSize(.small)
        }
        .padding(.leading, 20)
    }
}
