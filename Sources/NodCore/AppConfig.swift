import Foundation

public enum BatteryPolicy: String, Codable, CaseIterable, Sendable {
    case unchanged
    case allowSleep
    case stopServers
}

public struct CommandConfig: Codable, Equatable, Sendable {
    public var isEnabled = false
    /// Only strict subfolders of these can be opened with `nod start`.
    public var roots: [String] = []
    /// Stops a server opened by `nod` after this long without activity. 0 means never.
    public var idleMinutes = 60

    public init(isEnabled: Bool = false, roots: [String] = [], idleMinutes: Int = 60) {
        self.isEnabled = isEnabled
        self.roots = roots
        self.idleMinutes = idleMinutes
    }

    /// Tolerates missing keys, so a setting added later never resets the others.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        roots = try values.decodeIfPresent([String].self, forKey: .roots) ?? []
        idleMinutes = try values.decodeIfPresent(Int.self, forKey: .idleMinutes) ?? 60
    }
}

public struct MonitoredServiceConfig: Codable, Equatable, Sendable {
    public static let hoursRange = 3...72

    public var isEnabled = false
    public var name = ""
    public var url = ""
    /// Dot-separated path to the version in the JSON response, such as `build.version`.
    public var versionField = "version"
    /// `owner/name` on GitHub.
    public var repository = ""
    public var checkEveryHours = 6

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        url = try values.decodeIfPresent(String.self, forKey: .url) ?? ""
        versionField = try values.decodeIfPresent(String.self, forKey: .versionField) ?? "version"
        repository = try values.decodeIfPresent(String.self, forKey: .repository) ?? ""
        checkEveryHours = try values.decodeIfPresent(Int.self, forKey: .checkEveryHours) ?? 6
    }
}

public struct AppConfig: Codable, Equatable, Sendable {
    public static let manyFoldersThreshold = 4

    public var folders: [FolderConfig] = []
    /// What "Start" brings back after "Stop" turned everything off.
    public var resumableFolders: [UUID] = []
    public var hasFinishedSetup = false
    public var preventsSleep = false
    public var batteryPolicy = BatteryPolicy.unchanged
    /// Overrides the automatic search for `claude`.
    public var claudePath: String?
    public var skipsIdleStopConfirmation = false
    /// Ends the session a server opens at startup, until a message needs it.
    public var startsSessionsOnDemand = true
    public var command = CommandConfig()
    public var service = MonitoredServiceConfig()
    public var remote = RemoteHostConfig()

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        folders = try values.decodeIfPresent([FolderConfig].self, forKey: .folders) ?? []
        resumableFolders = try values.decodeIfPresent([UUID].self, forKey: .resumableFolders) ?? []
        hasFinishedSetup = try values.decodeIfPresent(Bool.self, forKey: .hasFinishedSetup) ?? false
        preventsSleep = try values.decodeIfPresent(Bool.self, forKey: .preventsSleep) ?? false
        batteryPolicy = (try? values.decode(BatteryPolicy.self, forKey: .batteryPolicy)) ?? .unchanged
        claudePath = try values.decodeIfPresent(String.self, forKey: .claudePath)
        skipsIdleStopConfirmation =
            try values.decodeIfPresent(Bool.self, forKey: .skipsIdleStopConfirmation) ?? false
        startsSessionsOnDemand = try values.decodeIfPresent(Bool.self, forKey: .startsSessionsOnDemand) ?? true
        command = (try? values.decode(CommandConfig.self, forKey: .command)) ?? CommandConfig()
        service = (try? values.decode(MonitoredServiceConfig.self, forKey: .service)) ?? MonitoredServiceConfig()
        remote = (try? values.decode(RemoteHostConfig.self, forKey: .remote)) ?? RemoteHostConfig()
    }
}

/// Reads and writes the configuration, readable by the current user only.
public struct ConfigStore: Sendable {
    public let file: URL

    public init(file: URL) {
        self.file = file
    }

    /// A damaged file is set aside, never overwritten silently.
    public func load() -> AppConfig {
        guard let data = try? Data(contentsOf: file) else { return AppConfig() }
        do {
            return try JSONDecoder().decode(AppConfig.self, from: data)
        } catch {
            let backup = file.deletingPathExtension().appendingPathExtension("damaged.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: file, to: backup)
            return AppConfig()
        }
    }

    public func save(_ config: AppConfig) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try PrivateFile.write(encoder.encode(config), to: file)
    }
}

enum PrivateFile {
    /// Replaces the file in one step. It is never readable by others, not even for a moment.
    static func write(_ data: Data, to file: URL) throws {
        let draft = file.appendingPathExtension("new")
        let files = FileManager.default
        try? files.removeItem(at: draft)
        guard files.createFile(atPath: draft.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        guard rename(draft.path, file.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
