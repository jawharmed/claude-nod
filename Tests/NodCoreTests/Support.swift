import Foundation

@testable import NodCore

/// A folder that disappears with the test.
final class TemporaryFolder: Sendable {
    let url: URL

    init() throws {
        let created = FileManager.default.temporaryDirectory.appending(path: "nod-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: created, withIntermediateDirectories: true)
        url = URL(filePath: FolderPolicy.realPath(created.path)!, directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    @discardableResult
    func makeFolder(_ name: String) throws -> String {
        let folder = url.appending(path: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.path
    }

    /// Installs the fake `claude` and returns its path.
    func installFakeClaude(mode: String = "") throws -> String {
        let bin = try makeFolder("bin")
        let source = Bundle.module.url(forResource: "Fixtures/claude", withExtension: nil)!
        let target = "\(bin)/claude"
        try FileManager.default.copyItem(atPath: source.path, toPath: target)
        try Data(mode.utf8).write(to: URL(filePath: "\(bin)/mode"))
        return target
    }
}

func permissions(of file: URL) throws -> Int? {
    try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
}

@MainActor
func waitUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async -> Bool {
    let deadline = Date.now.addingTimeInterval(timeout)
    while !condition() {
        if Date.now > deadline { return false }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return true
}
