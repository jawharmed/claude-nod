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
        if state.phase == .waitingForNetwork, model.manager.isOnline {
            return String(localized: "Can't reach Claude, retrying")
        }
        if state.phase == .running, state.sessions.isEmpty {
            return String(localized: "Ready", comment: "State of a folder that waits for a message")
        }
        return state.phase.label ?? String(localized: "\(state.sessions.count) sessions")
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
            Text(explanation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if model.isWaitingForTerminal(problem, in: folder) {
                Label("Waiting for your answer in the terminal…", systemImage: "terminal")
                    .font(.callout)
            } else {
                HStack {
                    Button(action.title) { model.perform(action, for: folder) }
                    if action.needsAnotherTry {
                        Button("Try Again") { model.perform(.tryAgain, for: folder) }
                    } else {
                        Button("Show Log") { model.showLog(of: folder) }
                    }
                }
                .controlSize(.small)
            }
        }
        .padding(.leading, 20)
    }

    /// The place chosen in Settings is wrong, so installing Claude Code again wouldn't help.
    private var isMisplaced: Bool { problem == .claudeNotFound && model.manager.config.claudePath != nil }
    private var action: ProblemAction { isMisplaced ? .openSettings : problem.action }

    private var explanation: String {
        guard isMisplaced else { return problem.explanation }
        return String(
            localized: """
                The claude command isn't where Settings says. Choose it again, or let Claude Nod find it.
                """)
    }
}
