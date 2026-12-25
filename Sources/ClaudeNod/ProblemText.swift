import AppKit
import NodCore

/// The one thing to do about a problem.
enum ProblemAction {
    case installClaude, updateClaude, openSettings, signIn, approveInTerminal, removeFolder, tryAgain, showHelp

    /// The fix happens elsewhere, so the app can't know when it's done.
    var needsAnotherTry: Bool { [.installClaude, .updateClaude, .openSettings, .showHelp].contains(self) }

    var title: String {
        switch self {
        case .installClaude: String(localized: "How to Install")
        case .updateClaude: String(localized: "How to Update")
        case .openSettings: String(localized: "Open Settings…")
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
        case .thirdPartyProvider:
            String(
                localized: """
                    Claude Code uses a third-party provider. Remote Control only works with a claude.ai account.
                    """)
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
        case .wrongCredential, .blockedByOrganization, .thirdPartyProvider, .unsupportedConfiguration: .showHelp
        }
    }
}

enum Links {
    static let installClaude = URL(string: "https://code.claude.com/docs/en/setup")!
    static let remoteControlHelp = URL(string: "https://code.claude.com/docs/en/remote-control#troubleshooting")!
    static let trustedDevices = URL(string: "https://claude.ai/settings/account")!
    static let repository = URL(string: "https://github.com/jawharmed/claude-nod")!
    static let issues = URL(string: "https://github.com/jawharmed/claude-nod/issues")!
    static let documentation = URL(string: "https://github.com/jawharmed/claude-nod/tree/main/docs")!
}

/// Something to answer in a terminal.
enum TerminalQuestion: Hashable {
    case approval(FolderConfig.ID)
    case signIn

    var directoryName: String {
        switch self {
        case .approval(let id): id.uuidString.lowercased()
        case .signIn: "sign-in"
        }
    }
}

extension AppModel {
    func perform(_ action: ProblemAction, for folder: FolderConfig) {
        switch action {
        case .installClaude, .updateClaude: open(Links.installClaude)
        case .showHelp: open(Links.remoteControlHelp)
        case .removeFolder: Task { await manager.removeFolder(folder.id) }
        case .tryAgain: Task { await manager.start(folder.id) }
        case .openSettings: showSettings(.general)
        case .signIn: ask(.signIn) { try $0.signIn() }
        case .approveInTerminal: ask(.approval(folder.id)) { try $0.approve(folder) }
        }
    }

    func isWaitingForTerminal(_ problem: ServerProblem, in folder: FolderConfig) -> Bool {
        openQuestions[problem == .notSignedIn ? .signIn : .approval(folder.id)] != nil
    }

    private func open(_ url: URL) {
        closePanel()
        NSWorkspace.shared.open(url)
    }

    /// Tries again once the user is done, so there is nothing left to click.
    private func ask(_ question: TerminalQuestion, _ body: @escaping (TerminalApproval) throws -> Void) {
        closePanel()
        openQuestions[question]?.cancel()
        openQuestions[question] = Task {
            await answer(question, body)
            if !Task.isCancelled { openQuestions[question] = nil }
        }
    }

    private func answer(_ question: TerminalQuestion, _ body: (TerminalApproval) throws -> Void) async {
        guard let path = await ClaudeProvider().path(customPath: manager.config.claudePath) else {
            open(Links.installClaude)
            return
        }
        let directory = paths.support.appending(path: "Approval/\(question.directoryName)", directoryHint: .isDirectory)
        let terminal = TerminalApproval(claudePath: path, directory: directory)
        do {
            try body(terminal)
        } catch {
            Confirmation.showError(
                String(localized: "The terminal couldn't be opened."), detail: error.localizedDescription)
            return
        }
        await terminal.waitUntilFinished()
        guard !Task.isCancelled else { return }
        for id in foldersWaiting(for: question) { Task { await manager.start(id) } }
    }

    /// One sign-in unblocks every folder.
    private func foldersWaiting(for question: TerminalQuestion) -> [FolderConfig.ID] {
        switch question {
        case .approval(let id): [id]
        case .signIn:
            manager.config.folders.map(\.id).filter { manager.state(of: $0).phase == .failed(.notSignedIn) }
        }
    }
}
