import NodCore
import SwiftUI

struct SessionSection: View {
    private static let visibleRows = 6
    let sessions: [SessionItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                SectionTitle("Sessions")
                Text("Memory includes each session's own MCP servers.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if sessions.count > Self.visibleRows {
                ScrollView { rows }
                    .frame(height: 210)
            } else {
                rows
            }
        }
        .padding()
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(sessions) { SessionRow(item: $0) }
        }
    }
}

private struct SessionRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var isEnding = false
    let item: SessionItem

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .lineLimit(1)
                TimelineView(.everyMinute) { context in
                    Text(detail(at: context.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .help(
                    "Memory of this session and everything it started: its own copy of your MCP servers, and the commands Claude runs."
                )
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button("End \(name)", systemImage: "xmark", action: end)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("End this session. A message from your phone brings it back.")
                .disabled(isEnding)
        }
        .contentShape(.rect)
        .contextMenu {
            if let url = item.session.url {
                Button("Open in Claude") { openURL(url) }
            }
            Button("End Session", role: .destructive, action: end)
                .disabled(isEnding)
        }
    }

    private var name: String { item.session.name ?? String(localized: "New session") }

    private func detail(at date: Date) -> String {
        let duration = Format.duration(date.timeIntervalSince(item.session.startedAt))
        return [item.folder.name, duration, Format.memory(item.session.memory)].joined(separator: " · ")
    }

    private func end() { isEnding = model.end(item.session, in: item.folder) }
}
