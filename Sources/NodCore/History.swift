import Foundation

public struct HistoryEvent: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case serverStarted, serverStopped, sessionStarted, memory
    }

    public let date: Date
    public let kind: Kind
    /// Folder name for servers and sessions. Never the path.
    public let folder: String?
    /// Lets a session that comes back after a restart count once.
    public let session: String?
    /// Bytes, for `memory` events.
    public let memory: UInt64?

    public init(date: Date, kind: Kind, folder: String? = nil, session: String? = nil, memory: UInt64? = nil) {
        self.date = date
        self.kind = kind
        self.folder = folder
        self.session = session
        self.memory = memory
    }
}

/// An append-only local file. It is read only while the dashboard is open.
public actor HistoryStore {
    public static let keptDays = 90

    private let file: URL
    private var lastPruned = Date.distantPast

    public init(file: URL) {
        self.file = file
    }

    public func append(_ event: HistoryEvent) {
        if event.date.timeIntervalSince(lastPruned) > 24 * 3600 { prune(now: event.date) }
        guard let line = try? Self.encoder.encode(event) + Data("\n".utf8) else { return }
        if !FileManager.default.fileExists(atPath: file.path) {
            FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line)
    }

    public func events() -> [HistoryEvent] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        return data.split(separator: UInt8(ascii: "\n")).compactMap {
            try? Self.decoder.decode(HistoryEvent.self, from: Data($0))
        }
    }

    public func clear() throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }

    func prune(now: Date) {
        lastPruned = now
        let limit = now.addingTimeInterval(-Double(Self.keptDays) * 24 * 3600)
        let all = events()
        let kept = all.filter { $0.date >= limit }
        guard kept.count < all.count else { return }
        let lines = kept.compactMap { try? Self.encoder.encode($0) + Data("\n".utf8) }
        try? PrivateFile.write(Data(lines.joined()), to: file)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}

/// What the dashboard shows, computed from raw events.
public struct HistorySummary: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public let date: Date
        public var activeTime: TimeInterval = 0
        public var sessions = 0
        public var id: Date { date }
    }

    public struct FolderCount: Equatable, Identifiable, Sendable {
        public let folder: String
        public let sessions: Int
        public var id: String { folder }
    }

    public struct MemoryPoint: Equatable, Identifiable, Sendable {
        public let date: Date
        public let bytes: UInt64
        public var id: Date { date }
    }

    public let days: [Day]
    public let folders: [FolderCount]
    public let memory: [MemoryPoint]

    public var activeTime: TimeInterval { days.reduce(0) { $0 + $1.activeTime } }
    public var sessions: Int { days.reduce(0) { $0 + $1.sessions } }
    public var peakMemory: UInt64 { memory.map(\.bytes).max() ?? 0 }

    public init(events: [HistoryEvent], days dayCount: Int, now: Date, calendar: Calendar) {
        let today = calendar.startOfDay(for: now)
        let starts = (0..<dayCount).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let first = starts.first ?? today
        let sorted = events.sorted { $0.date < $1.date }

        var days = Dictionary(uniqueKeysWithValues: starts.map { ($0, Day(date: $0)) })
        var folders: [String: Int] = [:]
        var counted: Set<String> = []
        for event in sorted where event.kind == .sessionStarted && event.date >= first && event.date <= now {
            if let session = event.session, !counted.insert(session).inserted { continue }
            days[calendar.startOfDay(for: event.date)]?.sessions += 1
            folders[event.folder ?? "", default: 0] += 1
        }
        for interval in Self.activeIntervals(in: sorted, now: now) {
            for start in starts {
                guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
                let overlap = min(interval.end, end).timeIntervalSince(max(interval.start, start))
                days[start]?.activeTime += max(0, overlap)
            }
        }
        self.days = starts.compactMap { days[$0] }
        self.folders = folders.map { FolderCount(folder: $0.key, sessions: $0.value) }
            .sorted { ($0.sessions, $1.folder) > ($1.sessions, $0.folder) }
        self.memory = Self.thinned(
            sorted.compactMap { event in
                guard event.kind == .memory, event.date >= first, let bytes = event.memory else { return nil }
                return MemoryPoint(date: event.date, bytes: bytes)
            })
    }

    /// Time with at least one server running. If the app died before writing the end of an
    /// interval, the next memory sample or start tells how long it really lasted.
    static func activeIntervals(in events: [HistoryEvent], now: Date) -> [DateInterval] {
        let longestSilence: TimeInterval = 15 * 60
        var intervals: [DateInterval] = []
        var running: Set<String> = []
        var start: Date?
        var lastSeen = Date.distantPast

        func close(at end: Date) {
            if let begin = start, end > begin { intervals.append(DateInterval(start: begin, end: end)) }
            start = nil
            running = []
        }
        for event in events where event.date <= now {
            if start != nil, event.date.timeIntervalSince(lastSeen) > longestSilence { close(at: lastSeen) }
            switch event.kind {
            case .serverStarted:
                running.insert(event.folder ?? "")
                start = start ?? event.date
            case .serverStopped:
                running.remove(event.folder ?? "")
                if running.isEmpty { close(at: event.date) }
            case .memory:
                // The app only samples while a server runs.
                start = start ?? event.date
            case .sessionStarted:
                break
            }
            lastSeen = event.date
        }
        close(at: now.timeIntervalSince(lastSeen) > longestSilence ? lastSeen : now)
        return intervals
    }

    /// Keeps the highest value of each group, so peaks survive.
    static func thinned(_ points: [MemoryPoint], limit: Int = 300) -> [MemoryPoint] {
        guard points.count > limit else { return points }
        let size = Int((Double(points.count) / Double(limit)).rounded(.up))
        return stride(from: 0, to: points.count, by: size).compactMap { start in
            points[start..<min(start + size, points.count)].max { $0.bytes < $1.bytes }
        }
    }
}
