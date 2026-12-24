import Charts
import NodCore
import SwiftUI

private struct ChartSection<Content: View>: View {
    let title: LocalizedStringKey
    var height: Double = 150
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content.frame(height: height)
        }
    }
}

struct ActivityChart: View {
    let days: [HistorySummary.Day]

    var body: some View {
        ChartSection(title: "Active hours per day") {
            Chart(days) { day in
                BarMark(x: .value("Day", day.date, unit: .day), y: .value("Hours", day.activeTime / 3600))
            }
        }
    }
}

struct SessionChart: View {
    let days: [HistorySummary.Day]

    var body: some View {
        ChartSection(title: "Sessions per day") {
            Chart(days) { day in
                BarMark(x: .value("Day", day.date, unit: .day), y: .value("Sessions", day.sessions))
            }
        }
    }
}

struct ProjectChart: View {
    private static let visibleProjects = 8
    let folders: [HistorySummary.FolderCount]

    var body: some View {
        if !folders.isEmpty {
            let visible = folders.prefix(Self.visibleProjects)
            ChartSection(title: "Sessions per project", height: Double(visible.count) * 40) {
                Chart(visible) { folder in
                    BarMark(x: .value("Sessions", folder.sessions), y: .value("Project", folder.folder))
                        .annotation(position: .trailing) {
                            Text(folder.sessions, format: .number).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden)
            }
        }
    }
}

struct MemoryChart: View {
    let points: [HistorySummary.MemoryPoint]

    var body: some View {
        if !points.isEmpty {
            ChartSection(title: "Memory used by servers and sessions") {
                Chart(points) { point in
                    LineMark(x: .value("Time", point.date), y: .value("Memory", Double(point.bytes)))
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let bytes = value.as(Double.self) { Text(Format.memory(UInt64(max(0, bytes)))) }
                        }
                    }
                }
            }
        }
    }
}
