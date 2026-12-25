import Foundation

/// A session as `claude agents --json` describes it, the documented way to read sessions from a script.
public struct ListedSession: Identifiable, Equatable, Sendable {
    public let pid: Int32
    public let name: String?
    public let directory: String?
    public let startedAt: Date?
    /// `nil` until Claude Code reports it, a few seconds after the session starts.
    public let isIdle: Bool?
    /// Unknown for a session on another computer.
    public var memory: UInt64?

    public var id: Int32 { pid }
    public var folderName: String? { directory.map { URL(filePath: $0).lastPathComponent } }

    public init(
        pid: Int32, name: String? = nil, directory: String? = nil, startedAt: Date? = nil, isIdle: Bool? = nil,
        memory: UInt64? = nil
    ) {
        self.pid = pid
        self.name = name
        self.directory = directory
        self.startedAt = startedAt
        self.isIdle = isIdle
        self.memory = memory
    }

    private struct Entry: Decodable {
        let pid: Int32?
        let name: String?
        let cwd: String?
        let startedAt: Double?
        let status: String?
    }

    /// `nil` when the text isn't a list of sessions. Sessions without a process aren't running.
    static func parse(_ data: Data) -> [ListedSession]? {
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return nil }
        var seen: Set<Int32> = []
        return entries.compactMap { entry in
            guard let pid = entry.pid, seen.insert(pid).inserted else { return nil }
            return ListedSession(
                pid: pid, name: entry.name, directory: entry.cwd,
                startedAt: entry.startedAt.map { Date(timeIntervalSince1970: $0 / 1000) },
                isIdle: entry.status.map { $0 == "idle" })
        }
    }
}
