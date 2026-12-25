import Foundation

/// The limits of the `nod` command: it only reaches strict subfolders of the allowed roots.
public struct FolderPolicy: Sendable {
    public enum Violation: Error, Equatable, Sendable {
        case disabled
        case noSuchFolder(String)
        case outsideRoots(String)
    }

    private let config: CommandConfig

    public init(config: CommandConfig) {
        self.config = config
    }

    /// Returns the real path of an allowed folder.
    ///
    /// Relative names are looked up in the caller's directory, then in each root, so
    /// `nod start my-app` works from anywhere.
    public func resolve(_ path: String, from directory: String) throws(Violation) -> String {
        guard config.isEnabled else { throw .disabled }
        let roots = config.roots.compactMap(Self.realPath)
        let candidates =
            path.hasPrefix("/") || path.hasPrefix("~")
            ? [NSString(string: path).expandingTildeInPath]
            : ([directory] + roots).map { "\($0)/\(path)" }

        let existing = candidates.compactMap(Self.realPath)
        guard !existing.isEmpty else { throw .noSuchFolder(path) }
        guard let allowed = existing.first(where: { folder in roots.contains { Self.isStrict(folder, inside: $0) } })
        else { throw .outsideRoots(path) }
        return allowed
    }

    /// Asks the file system for the folder's true path: links and `..` resolved, exact case.
    public static func realPath(_ path: String) -> String? {
        guard path.hasPrefix("/"), !path.utf8.contains(0) else { return nil }
        let descriptor = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(descriptor, F_GETPATH, &buffer) == 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    /// The home folder, or one that contains it, would open far more than projects.
    public static func isTooBroad(_ root: String, home: String = NSHomeDirectory()) -> Bool {
        guard let home = realPath(home) else { return root == "/" }
        return root == home || isStrict(home, inside: root)
    }

    private static func isStrict(_ folder: String, inside root: String) -> Bool {
        let folderParts = folder.split(separator: "/")
        let rootParts = root.split(separator: "/")
        return folderParts.count > rootParts.count && folderParts.starts(with: rootParts)
    }
}
