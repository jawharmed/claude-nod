import NodCore
import SwiftUI

/// Sessions Claude Nod doesn't run: it shows them and never touches them.
struct OtherSessionsSection: View {
    let sessions: [ListedSession]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                SectionTitle("Other sessions on this Mac")
                Text("Started outside Claude Nod, such as in a terminal.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ListedSessionRows(sessions: sessions)
        }
        .padding()
    }
}

struct RemoteSessionsSection: View {
    @Environment(AppModel.self) private var model
    private var remote: RemoteSessions { model.remote }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle("Sessions on \(model.manager.config.remote.host)")
                    .lineLimit(1)
                Spacer()
                Button("Check Now", systemImage: "arrow.clockwise", action: check)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .disabled(remote.isChecking)
                    .help("Check Now")
            }
            if !remote.sessions.isEmpty {
                ListedSessionRows(sessions: remote.sessions)
            } else {
                RemoteStatusText(remote: remote)
            }
        }
        .padding()
        // Once per opening: closing the panel removes this view.
        .task { await remote.refreshIfNeeded() }
    }

    private func check() { Task { await remote.refresh() } }
}

/// The result of the last connection, in the panel and in the settings.
struct RemoteStatusText: View {
    let remote: RemoteSessions

    var body: some View {
        Text(text)
            .foregroundStyle(isProblem ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var isProblem: Bool { remote.problem != nil && !remote.isChecking }

    private var text: String {
        if remote.isChecking { return String(localized: "Checking…") }
        if let problem = remote.problem { return problem.text }
        guard remote.checkedAt != nil else { return String(localized: "Not checked yet") }
        return remote.sessions.isEmpty
            ? String(localized: "No session running") : String(localized: "\(remote.sessions.count) sessions")
    }
}

private struct ListedSessionRows: View {
    private static let visibleRows = 4
    let sessions: [ListedSession]

    var body: some View {
        if sessions.count > Self.visibleRows {
            ScrollView { rows }
                .frame(height: 134)  // Cuts a row in half, to show that the list goes on.
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(sessions) { ListedSessionRow(session: $0) }
        }
    }
}

private struct ListedSessionRow: View {
    let session: ListedSession

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(session.name ?? String(localized: "New session"))
                    .lineLimit(1)
                TimelineView(.everyMinute) { context in
                    Text(detail(at: context.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let isIdle = session.isIdle {
                Text(isIdle ? "Idle" : "Working")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func detail(at date: Date) -> String {
        [
            session.folderName,
            session.startedAt.map { Format.duration(date.timeIntervalSince($0)) },
            session.memory.map(Format.memory),
        ].compactMap(\.self).joined(separator: " · ")
    }
}

extension RemoteProblem {
    fileprivate var text: String {
        switch self {
        case .refused:
            String(
                localized:
                    "The server refused the connection. If your SSH key has a passphrase, load it with ssh-add, then check again."
            )
        case .unknownIdentity:
            String(
                localized: "This server isn't approved yet. Connect to it once with ssh in Terminal, then check again.")
        case .unreachable: String(localized: "The server can't be reached.")
        case .claudeNotFound: String(localized: "The claude command wasn't found on the server.")
        case .unreadable: String(localized: "Claude Code couldn't list its sessions. Update it on the server.")
        }
    }
}
