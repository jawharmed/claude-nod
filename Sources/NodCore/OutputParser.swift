import Foundation

/// What one line of `claude remote-control` output means to the app.
public enum ServerEvent: Equatable, Sendable {
    case environment(URL)
    /// Connected and waiting for messages.
    case ready
    case reconnecting
    case problem(ServerProblem)
}

public enum OutputParser {
    public static func parse(line rawLine: String) -> ServerEvent? {
        let line = withoutTimestamp(withoutControlSequences(rawLine)).trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("Code anywhere"), let url = claudeURL(in: line) {
            return .environment(url)
        }
        if line == "Ready" || line.hasPrefix("Connected ·") || line.hasPrefix("Reconnected") { return .ready }
        if line.hasPrefix("Reconnecting") { return .reconnecting }
        return ServerProblem.parse(line).map(ServerEvent.problem)
    }

    /// Only accepts HTTPS links to claude.ai: this URL ends up in a QR code.
    private static func claudeURL(in line: String) -> URL? {
        guard let match = line.firstMatch(of: /https:\/\/claude\.ai\/[^\s"'<>]+/) else { return nil }
        return URL(string: String(match.output))
    }

    private static func withoutTimestamp(_ line: String) -> String {
        String(line.trimmingPrefix(/\[\d{4}-\d{2}-\d{2}T[^\]]+\]\s/))
    }

    private static func withoutControlSequences(_ line: String) -> String {
        line.replacing(/\u{1B}\[[0-9;?]*[A-Za-z]/, with: "").replacing(/[\r\u{07}]/, with: "")
    }
}

/// Splits a growing file into complete lines, keeping the unfinished tail for later.
public struct LineBuffer: Sendable {
    private static let maximumTail = 64 * 1024
    private var tail = Data()

    public init() {}

    public mutating func append(_ data: Data) -> [String] {
        tail.append(data)
        var pieces = tail.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        let unfinished = pieces.popLast() ?? Data()
        let lines = pieces.map { String(decoding: $0, as: UTF8.self) }
        tail = unfinished.count > Self.maximumTail ? Data() : Data(unfinished)
        return lines.filter { !$0.isEmpty }
    }
}
