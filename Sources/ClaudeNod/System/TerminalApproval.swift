import AppKit
import NodCore

/// Opens a terminal once, so the user can answer Claude Code's own questions.
/// The app never approves a folder itself.
struct TerminalApproval {
    /// Scripts never change. Paths travel in separate files, so none is ever pasted into shell code.
    private static let approveScript = """
        #!/bin/bash
        here="$(cd "$(dirname "$0")" && pwd)"
        trap 'touch "$here/finished"' EXIT
        claude="$(cat "$here/claude-path")"
        cd "$(cat "$here/folder-path")" || exit 1
        clear
        cat "$here/instructions"
        echo
        "$claude" remote-control --permission-mode default --spawn same-dir

        """
    private static let signInScript = """
        #!/bin/bash
        here="$(cd "$(dirname "$0")" && pwd)"
        trap 'touch "$here/finished"' EXIT
        "$(cat "$here/claude-path")" auth login

        """

    let claudePath: String
    /// One per question, so two terminals can be open at once.
    let directory: URL

    private var finished: URL { directory.appending(path: "finished") }

    /// Returns once the terminal is done, whatever the answer was.
    func waitUntilFinished() async {
        let descriptor = Darwin.open(directory.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: .write, queue: .global(qos: .utility))
        let changes = AsyncStream<Void> { continuation in
            source.setEventHandler { continuation.yield() }
            source.setCancelHandler { close(descriptor) }
            source.activate()
            continuation.yield()  // It may have finished before the watch began.
        }
        for await _ in changes where FileManager.default.fileExists(atPath: finished.path) { break }
        source.cancel()
        // After a cancellation, the terminal may still be reading its files.
        if !Task.isCancelled { try? FileManager.default.removeItem(at: directory) }
    }

    func approve(_ folder: FolderConfig) throws {
        let instructions = String(
            localized: """
                Claude Code has a question about this folder. Read it, then answer here.
                When you see "Connected", press Control-C. Claude Nod then starts the folder.
                """)
        try open(
            "Approve", Self.approveScript, files: ["folder-path": folder.path, "instructions": instructions + "\n"])
    }

    func signIn() throws {
        try open("Sign in", Self.signInScript, files: [:])
    }

    private func open(_ name: String, _ script: String, files: [String: String]) throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? FileManager.default.removeItem(at: finished)
        for (file, text) in files.merging(["claude-path": claudePath], uniquingKeysWith: { first, _ in first }) {
            try Data(text.utf8).write(to: directory.appending(path: file))
        }
        let command = directory.appending(path: "\(name).command")
        try Data(script.utf8).write(to: command)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: command.path)
        NSWorkspace.shared.open(command)
    }
}
