import Foundation

/// Every location the app writes to.
public struct AppPaths: Sendable, Equatable {
    public static let bundleIdentifier = "io.github.jawharmed.ClaudeNod"
    /// Moves the app's own data elsewhere, for development and tests.
    public static let overrideVariable = "CLAUDE_NOD_HOME"

    public let support: URL
    public let logs: URL
    public let launchAgents: URL
    /// Kept distinct when the data is moved, so a development copy never touches real servers.
    public let labelPrefix: String

    public init(
        support: URL, logs: URL, launchAgents: URL,
        labelPrefix: String = "io.github.jawharmed.claude-nod.server."
    ) {
        self.support = support
        self.logs = logs
        self.launchAgents = launchAgents
        self.labelPrefix = labelPrefix
    }

    public static func standard(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> AppPaths {
        let library = URL.libraryDirectory
        let launchAgents = library.appending(path: "LaunchAgents", directoryHint: .isDirectory)
        if let override = environment[overrideVariable], override.hasPrefix("/") {
            let root = URL(filePath: override, directoryHint: .isDirectory)
            return AppPaths(
                support: root.appending(path: "Support", directoryHint: .isDirectory),
                logs: root.appending(path: "Logs", directoryHint: .isDirectory),
                launchAgents: launchAgents,
                labelPrefix: "io.github.jawharmed.claude-nod-dev.server."
            )
        }
        return AppPaths(
            support: library.appending(path: "Application Support/ClaudeNod", directoryHint: .isDirectory),
            logs: library.appending(path: "Logs/ClaudeNod", directoryHint: .isDirectory),
            launchAgents: launchAgents
        )
    }

    public var config: URL { support.appending(path: "config.json") }
    public var history: URL { support.appending(path: "history.jsonl") }
    public var controlSocket: URL { support.appending(path: "nod.sock") }

    public func label(for folder: UUID) -> String {
        labelPrefix + folder.uuidString.lowercased()
    }

    public func agentFile(for folder: UUID) -> URL {
        launchAgents.appending(path: "\(label(for: folder)).plist")
    }

    public func logFile(for folder: UUID) -> LogFile {
        LogFile(url: logs.appending(path: "\(folder.uuidString.lowercased()).log"))
    }

    /// Creates the private folders. Only the current user can read them.
    public func prepare() throws {
        for folder in [support, logs] {
            try FileManager.default.createDirectory(
                at: folder,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        }
        try FileManager.default.createDirectory(at: launchAgents, withIntermediateDirectories: true)
    }
}
