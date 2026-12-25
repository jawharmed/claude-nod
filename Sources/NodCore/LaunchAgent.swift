import Foundation

/// The LaunchAgent that keeps one folder's server alive outside the app.
public struct LaunchAgent: Equatable, Sendable {
    public let label: String
    public let folder: FolderConfig
    public let claudePath: String
    public let environment: [String: String]
    public let logFile: URL

    public init(label: String, folder: FolderConfig, claudePath: String, environment: [String: String], logFile: URL) {
        self.label = label
        self.folder = folder
        self.claudePath = claudePath
        self.environment = environment
        self.logFile = logFile
    }

    /// `RunAtLoad` and `KeepAlive` stay off: the app checks for duplicates before each start
    /// and applies a growing delay after crashes, which launchd can't do.
    public func propertyList() throws -> Data {
        let contents: [String: Any] = [
            "Label": label,
            "ProgramArguments": [claudePath] + folder.serverArguments,
            "WorkingDirectory": folder.path,
            "EnvironmentVariables": environment,
            "StandardOutPath": logFile.path,
            "StandardErrorPath": logFile.path,
            "RunAtLoad": false,
            "KeepAlive": false,
            // A clean stop takes about two seconds. Leave room for busy sessions.
            "ExitTimeOut": 20,
            // Without this, macOS throttles the server as a background job.
            "ProcessType": "Interactive",
            // System Settings then shows Claude Nod, not claude, among the background items.
            "AssociatedBundleIdentifiers": AppPaths.bundleIdentifier,
        ]
        return try PropertyListSerialization.data(fromPropertyList: contents, format: .xml, options: 0)
    }

    public func write(to file: URL) throws {
        try PrivateFile.write(propertyList(), to: file)
    }
}
