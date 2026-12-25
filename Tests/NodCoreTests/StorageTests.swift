import Foundation
import Testing

@testable import NodCore

@Suite struct ConfigStoreTests {
    @Test func savesPrivatelyAndReadsBack() throws {
        let temporary = try TemporaryFolder()
        let store = ConfigStore(file: temporary.url.appending(path: "config.json"))
        var config = AppConfig()
        config.folders = [FolderConfig(path: "/Projects/my-app", isActive: true, permissionMode: .plan)]
        config.batteryPolicy = .stopServers
        try store.save(config)
        #expect(store.load() == config)
        #expect(try permissions(of: store.file) == 0o600)
    }

    @Test func neverLoadsBypassPermissions() throws {
        let temporary = try TemporaryFolder()
        let store = ConfigStore(file: temporary.url.appending(path: "config.json"))
        let json = """
            {"folders": [{"id": "\(UUID())", "path": "/a", "permissionMode": "bypassPermissions", "capacity": 900}]}
            """
        try Data(json.utf8).write(to: store.file)
        let folder = try #require(store.load().folders.first)
        #expect(folder.permissionMode == .manual)
        #expect(folder.capacity == 32)
    }

    /// What an older version saved, before a setting was added.
    @Test func aMissingSettingDoesNotResetTheOthers() throws {
        let temporary = try TemporaryFolder()
        let store = ConfigStore(file: temporary.url.appending(path: "config.json"))
        let json = """
            {"command": {"isEnabled": true, "roots": ["/Projects"]}, "service": {"isEnabled": true, "name": "Home"}}
            """
        try Data(json.utf8).write(to: store.file)
        let config = store.load()
        #expect(config.command == CommandConfig(isEnabled: true, roots: ["/Projects"], idleMinutes: 60))
        #expect(config.service.name == "Home")
        #expect(config.service.checkEveryHours == 6)
    }

    @Test func setsADamagedFileAside() throws {
        let temporary = try TemporaryFolder()
        let store = ConfigStore(file: temporary.url.appending(path: "config.json"))
        try Data("{ damaged".utf8).write(to: store.file)
        #expect(store.load() == AppConfig())
        let backup = temporary.url.appending(path: "config.damaged.json")
        #expect(try String(contentsOf: backup, encoding: .utf8) == "{ damaged")
    }
}

@Suite struct LogFileTests {
    private let temporary: TemporaryFolder
    private let log: LogFile
    private let tooMuch = Data(repeating: UInt8(ascii: "x"), count: Int(LogFile.maximumSize) + 1)

    init() throws {
        temporary = try TemporaryFolder()
        log = LogFile(url: temporary.url.appending(path: "server.log"))
    }

    @Test func keepsAFewPrivateFiles() throws {
        for _ in 0..<(LogFile.keptArchives + 3) {
            try tooMuch.write(to: log.url)
            try log.prepareForStart()
        }
        #expect(log.size == 0)
        #expect(try permissions(of: log.url) == 0o600)
        let names = try FileManager.default.contentsOfDirectory(atPath: temporary.url.path).sorted()
        #expect(names == ["server.1.log", "server.2.log", "server.3.log", "server.log"])
    }

    @Test func trimsInPlaceWhileTheServerWrites() throws {
        try tooMuch.write(to: log.url)
        let descriptor = open(log.url.path, O_WRONLY | O_APPEND)
        defer { close(descriptor) }
        try log.trimWhileRunning()
        _ = write(descriptor, "after", 5)
        #expect(try String(contentsOf: log.url, encoding: .utf8) == "after")
        #expect(LogFile(url: log.archive(1)).size == UInt64(tooMuch.count))
    }
}

@Suite struct HistoryTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour, minute: minute))!
    }

    /// Samples every five minutes, as the app does while a server runs.
    private func samples(from start: Date, to end: Date) -> [HistoryEvent] {
        stride(from: start, to: end, by: 300).map { HistoryEvent(date: $0, kind: .memory, memory: 1) }
    }

    @Test func splitsActivityAtMidnight() {
        let (start, end) = (date(day: 1, hour: 23), date(day: 2, hour: 2))
        let events =
            [HistoryEvent(date: start, kind: .serverStarted, folder: "a")] + samples(from: start, to: end)
            + [HistoryEvent(date: end, kind: .serverStopped, folder: "a")]
        let summary = HistorySummary(events: events, days: 2, now: date(day: 2, hour: 12), calendar: calendar)
        #expect(summary.days.map(\.activeTime) == [3600, 7200])
    }

    @Test func overlappingServersCountOnce() {
        let events = [
            HistoryEvent(date: date(day: 1, hour: 10), kind: .serverStarted, folder: "a"),
            HistoryEvent(date: date(day: 1, hour: 10, minute: 5), kind: .serverStarted, folder: "b"),
            HistoryEvent(date: date(day: 1, hour: 10, minute: 10), kind: .serverStopped, folder: "a"),
            HistoryEvent(date: date(day: 1, hour: 10, minute: 20), kind: .serverStopped, folder: "b"),
        ]
        let summary = HistorySummary(events: events, days: 1, now: date(day: 1, hour: 12), calendar: calendar)
        #expect(summary.activeTime == 20 * 60)
    }

    @Test func aMissingEndDoesNotInventActivity() {
        let start = date(day: 1, hour: 10)
        let events =
            [HistoryEvent(date: start, kind: .serverStarted, folder: "a")]
            + samples(from: start, to: start.addingTimeInterval(1801))
        let summary = HistorySummary(events: events, days: 1, now: date(day: 1, hour: 20), calendar: calendar)
        #expect(summary.activeTime == 1800)
    }

    @Test func aResumedSessionCountsOnce() {
        let events = ["s1", "s1", "s2"].enumerated().map { index, id in
            HistoryEvent(date: date(day: 1, hour: 10 + index), kind: .sessionStarted, folder: "my-app", session: id)
        }
        let summary = HistorySummary(events: events, days: 1, now: date(day: 1, hour: 20), calendar: calendar)
        #expect(summary.sessions == 2)
        #expect(summary.folders == [.init(folder: "my-app", sessions: 2)])
    }

    @Test func thinningKeepsThePeak() {
        let points = (0..<1000).map {
            HistorySummary.MemoryPoint(date: Date(timeIntervalSince1970: Double($0)), bytes: $0 == 501 ? 9 : 1)
        }
        let thinned = HistorySummary.thinned(points, limit: 100)
        #expect(thinned.count <= 100)
        #expect(thinned.contains { $0.bytes == 9 })
    }

    @Test func forgetsOldEventsAndClears() async throws {
        let temporary = try TemporaryFolder()
        let store = HistoryStore(file: temporary.url.appending(path: "history.jsonl"))
        let now = date(day: 1, hour: 12)
        let old = now.addingTimeInterval(-Double(HistoryStore.keptDays + 1) * 86400)
        await store.append(HistoryEvent(date: old, kind: .memory, memory: 1))
        await store.append(HistoryEvent(date: now, kind: .memory, memory: 2))
        await store.prune(now: now)
        #expect(await store.events().map(\.memory) == [2])
        try await store.clear()
        #expect(await store.events().isEmpty)
    }
}
