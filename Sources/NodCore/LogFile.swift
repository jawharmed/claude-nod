import Foundation

/// One server's log: private, and bounded by rotation.
public struct LogFile: Sendable {
    static let maximumSize: UInt64 = 1024 * 1024
    static let keptArchives = 3

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// Call while the server is stopped. launchd opens the file again at the next start.
    public func prepareForStart() throws {
        let files = FileManager.default
        if size > Self.maximumSize {
            try? files.removeItem(at: archive(Self.keptArchives))
            for index in stride(from: Self.keptArchives - 1, through: 1, by: -1) {
                try? files.moveItem(at: archive(index), to: archive(index + 1))
            }
            try files.moveItem(at: url, to: archive(1))
        }
        if !files.fileExists(atPath: url.path) {
            files.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
    }

    /// Bounds the log of a server that never stops. launchd appends, so truncating is safe.
    public func trimWhileRunning() throws {
        guard size > Self.maximumSize else { return }
        try? FileManager.default.removeItem(at: archive(1))
        try FileManager.default.copyItem(at: url, to: archive(1))
        try FileHandle(forWritingTo: url).truncate(atOffset: 0)
    }

    public func remove() {
        for file in [url] + (1...Self.keptArchives).map(archive) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    var size: UInt64 {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.size] as? UInt64 ?? 0
    }

    func archive(_ index: Int) -> URL {
        url.deletingPathExtension().appendingPathExtension("\(index).log")
    }
}
