import Foundation

/// How Claude asks before acting. `bypassPermissions` is deliberately absent.
public enum PermissionMode: String, Codable, CaseIterable, Sendable {
    case manual = "default"
    case acceptEdits
    case plan
    case auto
    case dontAsk
}

/// How a server creates sessions on demand.
public enum SpawnMode: String, Codable, CaseIterable, Sendable {
    case sameDirectory = "same-dir"
    case worktree
    case singleSession = "session"
}

public struct FolderConfig: Codable, Identifiable, Hashable, Sendable {
    public static let capacityRange = 1...32

    public let id: UUID
    public var path: String
    /// The user wants a server in this folder.
    public var isActive: Bool
    /// Added by the `nod` command: leaves the list once stopped.
    public var isTemporary: Bool
    /// Started by the `nod` command: stops after a while without activity.
    public var stopsWhenIdle: Bool
    public var permissionMode: PermissionMode
    public var spawnMode: SpawnMode
    public var capacity: Int
    /// Empty means "use the folder name".
    public var namePrefix: String

    public init(
        id: UUID = UUID(),
        path: String,
        isActive: Bool = false,
        isTemporary: Bool = false,
        stopsWhenIdle: Bool = false,
        permissionMode: PermissionMode = .manual,
        spawnMode: SpawnMode = .sameDirectory,
        capacity: Int = 32,
        namePrefix: String = ""
    ) {
        self.id = id
        self.path = path
        self.isActive = isActive
        self.isTemporary = isTemporary
        self.stopsWhenIdle = stopsWhenIdle
        self.permissionMode = permissionMode
        self.spawnMode = spawnMode
        self.capacity = capacity
        self.namePrefix = namePrefix
    }

    /// Unknown modes, including a hand-edited `bypassPermissions`, fall back to the safest one.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        path = try values.decode(String.self, forKey: .path)
        isActive = try values.decodeIfPresent(Bool.self, forKey: .isActive) ?? false
        isTemporary = try values.decodeIfPresent(Bool.self, forKey: .isTemporary) ?? false
        stopsWhenIdle = try values.decodeIfPresent(Bool.self, forKey: .stopsWhenIdle) ?? false
        permissionMode = (try? values.decode(PermissionMode.self, forKey: .permissionMode)) ?? .manual
        spawnMode = (try? values.decode(SpawnMode.self, forKey: .spawnMode)) ?? .sameDirectory
        let storedCapacity = try values.decodeIfPresent(Int.self, forKey: .capacity) ?? 32
        capacity = min(max(storedCapacity, Self.capacityRange.lowerBound), Self.capacityRange.upperBound)
        namePrefix = try values.decodeIfPresent(String.self, forKey: .namePrefix) ?? ""
    }

    public var url: URL { URL(filePath: path, directoryHint: .isDirectory) }
    public var name: String { url.lastPathComponent }

    /// Arguments passed to `claude`, as an array: nothing here ever goes through a shell.
    ///
    /// The permission and spawn modes are always explicit. Without them Claude Code
    /// may start sessions in `auto` mode, or stop to ask which spawn mode to use.
    public var serverArguments: [String] {
        var arguments = [
            "remote-control",
            "--permission-mode", permissionMode.rawValue,
            "--spawn", spawnMode.rawValue,
        ]
        if spawnMode != .singleSession {
            arguments += ["--capacity", String(capacity)]
        }
        let prefix = namePrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        // The `=` form keeps a prefix that starts with a dash from reading as a flag.
        return arguments + ["--remote-control-session-name-prefix=\(prefix.isEmpty ? name : prefix)"]
    }
}
