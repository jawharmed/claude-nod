import AppKit
import NodCore

/// The one thing to do about a problem.
enum ProblemAction {
    case installClaude, updateClaude, signIn, approveInTerminal, removeFolder, tryAgain, showHelp

    var title: String {
        switch self {
        case .installClaude: String(localized: "How to Install")
        case .updateClaude: String(localized: "How to Update")
        case .signIn: String(localized: "Sign In…")
        case .approveInTerminal: String(localized: "Approve in Terminal…")
        case .removeFolder: String(localized: "Remove")
        case .tryAgain: String(localized: "Try Again")
        case .showHelp: String(localized: "Get Help")
        }
    }
}

extension ServerProblem {
    /// What happened and why, in one or two short sentences.
    var explanation: String {
        switch self {
        case .claudeNotFound:
            String(localized: "Claude Code isn't installed, or Claude Nod can't find it.")
        case .claudeTooSlow:
            String(localized: "Claude Code took too long to answer. The Mac may be busy.")
        case .claudeOutdated(let found, let required):
            String(localized: "Claude Code \(found) is too old. Version \(required) or later is needed.")
        case .notSignedIn:
            String(localized: "Claude Code is signed out. Sign in with your claude.ai account.")
        case .wrongCredential(let name):
            String(
                localized: """
                    Claude Code uses \(name). Remote Control only works with a claude.ai account: \
                    remove it, then sign in.
                    """)
        case .folderMissing:
            String(localized: "This folder was moved or deleted.")
        case .folderNotTrusted:
            String(localized: "Claude Code doesn't trust this folder yet. Only you can approve it.")
        case .homeFolderNotSupported:
            String(localized: "Claude Code can't run in your home folder. Choose a folder inside it.")
        case .confirmationNeeded:
            String(localized: "Claude Code asks you to confirm Remote Control once.")
        case .alreadyRunning(let pid?):
            String(
                localized: """
                    Remote Control already runs in this folder, outside Claude Nod (process \(String(pid))). \
                    Stop it there first, or your sessions couldn't be resumed.
                    """)
        case .alreadyRunning(nil):
            String(localized: "Remote Control already runs in this folder, outside Claude Nod. Stop it there first.")
        case .servedByClaudeApp:
            String(
                localized: """
                    The Claude desktop app already offers this folder to your phone. In its settings, under Code, \
                    set Remote Control to “Only continue existing sessions”.
                    """)
        case .blockedByOrganization:
            String(localized: "Your organization doesn't allow Remote Control. Ask an owner to turn it on.")
        case .unsupportedConfiguration(let detail):
            String(localized: "This Claude Code setup can't use Remote Control: \(detail)")
        case .repeatedFailures(let message?):
            String(localized: "The server stopped several times in a row. Last message: \(message)")
        case .repeatedFailures(nil):
            String(localized: "The server stopped several times in a row. The log may say why.")
        case .noConnection:
            String(localized: "Claude can't be reached. Claude Nod keeps trying.")
        case .other(let message):
            String(localized: "The server couldn't start: \(message)")
        }
    }

    var action: ProblemAction {
        switch self {
        case .claudeNotFound: .installClaude
        case .claudeOutdated: .updateClaude
        case .notSignedIn: .signIn
        case .folderNotTrusted, .confirmationNeeded: .approveInTerminal
        case .folderMissing, .homeFolderNotSupported: .removeFolder
        case .claudeTooSlow, .alreadyRunning, .servedByClaudeApp, .repeatedFailures, .noConnection, .other: .tryAgain
        case .wrongCredential, .blockedByOrganization, .unsupportedConfiguration: .showHelp
        }
    }
}

enum Links {
    static let installClaude = URL(string: "https://code.claude.com/docs/en/setup")!
    static let remoteControlHelp = URL(string: "https://code.claude.com/docs/en/remote-control#troubleshooting")!
    static let trustedDevices = URL(string: "https://claude.ai/settings/account")!
    static let repository = URL(string: "https://github.com/jawharmed/claude-nod")!
    static let documentation = URL(string: "https://github.com/jawharmed/claude-nod/tree/main/docs")!
}

extension AppModel {
    func perform(_ action: ProblemAction, for folder: FolderConfig) {
        switch action {
        case .installClaude, .updateClaude: open(Links.installClaude)
        case .showHelp: open(Links.remoteControlHelp)
        case .removeFolder: Task { await manager.removeFolder(folder.id) }
        case .tryAgain: Task { await manager.start(folder.id) }
        case .signIn: openTerminal(for: folder) { try $0.signIn() }
        case .approveInTerminal: openTerminal(for: folder) { try $0.approve(folder) }
        }
    }

    private func open(_ url: URL) {
        closePanel()
        NSWorkspace.shared.open(url)
    }

    /// Tries the folder again once the user is done, so there is nothing left to click.
    private func openTerminal(for folder: FolderConfig, _ body: @escaping (TerminalApproval) throws -> Void) {
        closePanel()
        Task {
            guard let path = await ClaudeProvider().path(customPath: manager.config.claudePath) else {
                open(Links.installClaude)
                return
            }
            do {
                let terminal = TerminalApproval(claudePath: path, paths: paths)
                try body(terminal)
                terminalWait?.cancel()
                terminalWait = Task {
                    await terminal.waitUntilFinished()
                    guard !Task.isCancelled else { return }
                    await manager.start(folder.id)
                }
            } catch {
                Confirmation.showError(
                    String(localized: "The terminal couldn't be opened."), detail: error.localizedDescription)
            }
        }
    }
}
