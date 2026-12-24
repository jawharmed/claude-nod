import AppKit
import NodCore

/// Opens a terminal once, so the user can answer Claude Code's own questions.
/// The app never approves a folder itself.
struct TerminalApproval {
    /// Scripts never change. Paths travel in separate files, so none is ever pasted into shell code.
    private static let approveScript = """
        #!/bin/bash
        here="$(cd "$(dirname "$0")" && pwd)"
        claude="$(cat "$here/claude-path")"
        cd "$(cat "$here/folder-path")" || exit 1
        clear
        cat "$here/instructions"
        echo
        "$claude" remote-control --permission-mode default --spawn same-dir

        """
    private static let signInScript = """
        #!/bin/bash
        "$(cat "$(dirname "$0")/claude-path")" auth login

        """

    let claudePath: String
    let paths: AppPaths

    func approve(_ folder: FolderConfig) throws {
        let instructions = String(
            localized: """
                Claude Code has a question about this folder. Read it, then answer here.
                When you see "Connected", press Control-C and start the folder in Claude Nod.
                """)
        try open(
            "Approve", Self.approveScript, files: ["folder-path": folder.path, "instructions": instructions + "\n"])
    }

    func signIn() throws {
        try open("Sign in", Self.signInScript, files: [:])
    }

    private func open(_ name: String, _ script: String, files: [String: String]) throws {
        let directory = paths.support.appending(path: "Approval", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        for (file, text) in files.merging(["claude-path": claudePath], uniquingKeysWith: { first, _ in first }) {
            try Data(text.utf8).write(to: directory.appending(path: file))
        }
        let command = directory.appending(path: "\(name).command")
        try Data(script.utf8).write(to: command)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: command.path)
        NSWorkspace.shared.open(command)
    }
}
