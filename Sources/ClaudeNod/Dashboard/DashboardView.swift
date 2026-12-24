import Charts
import NodCore
import SwiftUI

struct DashboardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.calendar) private var calendar
    @State private var days = 7
    @State private var summary: HistorySummary?

    var body: some View {
        ScrollView {
            if let summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 24) {
                    SummaryRow(summary: summary)
                    ActivityChart(days: summary.days)
                    SessionChart(days: summary.days)
                    ProjectChart(folders: summary.folders)
                    MemoryChart(points: summary.memory)
                }
                .padding()
            } else if summary != nil {
                ContentUnavailableView(
                    "Nothing to show yet", systemImage: "chart.bar",
                    description: Text("Start a folder. Its activity appears here, and stays on this Mac."))
            }
        }
        .frame(minWidth: 520, minHeight: 400)
        .toolbar {
            Picker("Period", selection: $days) {
                Text("7 days").tag(7)
                Text("30 days").tag(30)
                Text("90 days").tag(90)
            }
            .pickerStyle(.segmented)
            Button("Erase History…", systemImage: "trash", action: erase)
                .help("Erase History…")
        }
        .task(id: days) { await load() }
    }

    private func load() async {
        let events = await model.history.events()
        summary = HistorySummary(events: events, days: days, now: .now, calendar: calendar)
    }

    private func erase() {
        guard Confirmation.eraseHistory() else { return }
        Task {
            try? await model.history.clear()
            await load()
        }
    }
}

extension HistorySummary {
    var isEmpty: Bool { sessions == 0 && activeTime == 0 && memory.isEmpty }
}

private struct SummaryRow: View {
    let summary: HistorySummary

    var body: some View {
        HStack(alignment: .top, spacing: 40) {
            Figure(title: "Active time", value: Format.duration(summary.activeTime, units: [.hours, .minutes]))
            Figure(title: "Sessions", value: summary.sessions.formatted())
            Figure(title: "Peak memory", value: Format.memory(summary.peakMemory))
        }
    }
}

private struct Figure: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.title2).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
