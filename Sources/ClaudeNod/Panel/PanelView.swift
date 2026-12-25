import NodCore
import SwiftUI

struct PanelView: View {
    @Environment(AppModel.self) private var model
    @State private var isShowingCode = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isShowingCode {
                CodeView { isShowingCode = false }
            } else {
                PanelHeader()
                Divider()
                FolderSection()
                if !sessions.isEmpty {
                    Divider()
                    SessionSection(sessions: sessions)
                }
                if !model.manager.otherSessions.isEmpty {
                    Divider()
                    OtherSessionsSection(sessions: model.manager.otherSessions)
                }
                if model.manager.config.remote.isEnabled, model.manager.config.remote.hasValidHost {
                    Divider()
                    RemoteSessionsSection()
                }
                Divider()
                StatusSection()
                Divider()
                PanelFooter { isShowingCode = true }
            }
        }
        .frame(width: 380)
        .task { await keepFresh() }
    }

    private var sessions: [SessionItem] {
        model.manager.config.folders.flatMap { folder in
            model.manager.state(of: folder.id).sessions.map { SessionItem(folder: folder, session: $0) }
        }
    }

    /// Only while the panel is open: closing it cancels this task.
    private func keepFresh() async {
        var canAskClaude = true
        while !Task.isCancelled {
            if canAskClaude {
                canAskClaude = await model.manager.refreshPanel()
            } else {
                await model.manager.refreshAll()  // Looking for `claude` again each time would be slow.
            }
            try? await Task.sleep(for: .seconds(5))
        }
    }
}

struct SessionItem: Identifiable {
    let folder: FolderConfig
    let session: NodCore.Session
    var id: String { session.id }
}
