import Foundation

/// Puts `nod` where shells look for it, as a link to the copy inside the app.
enum CommandInstaller {
    static let link = URL.homeDirectory.appending(path: ".local/bin/nod")

    private static var bundled: URL {
        Bundle.main.bundleURL.appending(path: "Contents/Helpers/nod")
    }

    static var isInstalled: Bool { destination == bundled.path }

    private static var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
    }

    /// Replaces an older link of ours, never a file from another tool.
    static func install() throws {
        let files = FileManager.default
        try files.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let destination {
            guard destination.hasSuffix("/Contents/Helpers/nod") else { throw CocoaError(.fileWriteFileExists) }
            try files.removeItem(at: link)
        }
        try files.createSymbolicLink(at: link, withDestinationURL: bundled)
    }

    static func uninstall() throws {
        guard isInstalled else { return }
        try FileManager.default.removeItem(at: link)
    }
}
