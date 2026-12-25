import NodCore
import SwiftUI

struct PanelHeader: View {
    @Environment(AppModel.self) private var model

    private var manager: ServerManager { model.manager }
    private var isOn: Bool { !manager.engagedFolders.isEmpty }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: isOn ? "circle.fill" : "circle")
                .imageScale(.small)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(isOn ? "Remote Control is on" : "Remote Control is off")
                    .font(.headline)
                TimelineView(.everyMinute) { context in
                    Text(summary(at: context.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .help("Total for the servers, their sessions and everything the sessions started.")
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if isOn {
                Button("Restart", systemImage: "arrow.clockwise", action: model.restartAll)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Restart every running folder. Sessions come back.")
                    .keyboardShortcut("r")
                    .disabled(model.isRestarting)
                Button("Stop", action: model.stopAll)
            } else {
                Button("Start", action: start)
                    .buttonStyle(.borderedProminent)
                    .disabled(manager.config.folders.isEmpty)
            }
        }
        .padding()
    }

    private func summary(at date: Date) -> String {
        guard let since = manager.runningSince else {
            return waitingReason
        }
        let duration = Format.duration(date.timeIntervalSince(since))
        let sessions =
            manager.sessionCount == 0
            ? String(localized: "waiting for a message") : String(localized: "\(manager.sessionCount) sessions")
        return [duration, sessions, Format.memory(manager.totalMemory)].joined(separator: " · ")
    }

    private var waitingReason: String {
        if !isOn { return String(localized: "Start it to work from your phone.") }
        if manager.isPausedOnBattery { return String(localized: "Paused on battery") }
        if !manager.isOnline { return String(localized: "Waiting for network") }
        return String(localized: "Not connected yet")
    }

    private func start() { Task { await manager.startAll() } }
}
