import NodCore
import SwiftUI

/// The line under the name of a session: folder, duration and memory.
/// Only the folder gets shorter, so a long name never hides the figures.
struct SessionDetail: View {
    let folder: String?
    let startedAt: Date?
    let memory: UInt64?

    var body: some View {
        TimelineView(.everyMinute) { context in
            HStack(spacing: 0) {
                if let folder {
                    Text(folder).truncationMode(.middle)
                    if !figures(at: context.date).isEmpty { Text(verbatim: " · ").layoutPriority(1) }
                }
                Text(figures(at: context.date)).layoutPriority(1)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    private func figures(at date: Date) -> String {
        [
            startedAt.map { Format.duration(date.timeIntervalSince($0)) },
            memory.map(Format.memory),
        ].compactMap(\.self).joined(separator: " · ")
    }
}
