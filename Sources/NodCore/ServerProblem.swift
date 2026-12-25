import Foundation

/// Why a server can't run. The app turns each case into a sentence and one corrective action.
public enum ServerProblem: Error, Equatable, Sendable {
    case claudeNotFound
    /// The Mac is probably busy, for example just after waking up.
    case claudeTooSlow
    case claudeOutdated(found: String, required: String)
    case notSignedIn
    /// Another credential, such as `ANTHROPIC_API_KEY`, takes precedence over claude.ai.
    case wrongCredential(String)
    case folderMissing
    case folderNotTrusted
    case homeFolderNotSupported
    case confirmationNeeded
    case alreadyRunning(pid: Int32?)
    /// The Claude desktop app offers the same folder to the phone.
    case servedByClaudeApp
    case blockedByOrganization
    case unsupportedConfiguration(String)
    /// Claude Code uses Amazon Bedrock, Google Vertex AI or similar.
    case thirdPartyProvider
    case repeatedFailures(lastMessage: String?)
    /// Claude can't be reached, even if the Mac is on a network.
    case noConnection
    case other(String)

    /// Retrying can't help until someone acts.
    public var needsAction: Bool {
        switch self {
        case .other, .noConnection, .claudeTooSlow: false
        default: true
        }
    }

    /// Recognizes the documented messages of `claude remote-control`.
    /// Source: https://code.claude.com/docs/en/remote-control#troubleshooting
    static func parse(_ line: String) -> ServerProblem? {
        func has(_ text: String) -> Bool { line.localizedCaseInsensitiveContains(text) }

        if has("home-directory trust is never saved") { return .homeFolderNotSupported }
        if has("Workspace not trusted") { return .folderNotTrusted }
        if has("Remote Control did not start"), has("got no answer") { return .confirmationNeeded }
        if has("already served by the Claude app") { return .servedByClaudeApp }
        if has("already served by") || has("already being served") || has("already running in this directory") {
            return .alreadyRunning(pid: nil)
        }
        if has("must be logged in") || has("requires a claude.ai subscription.") { return .notSignedIn }
        if has("full-scope login token") { return .wrongCredential("CLAUDE_CODE_OAUTH_TOKEN") }
        if has("requires claude.ai subscription auth") {
            let known = ["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "apiKeyHelper"]
            return .wrongCredential(known.first(where: line.contains) ?? "API key")
        }
        if isConnectionTrouble(line) { return .noConnection }
        if has("organization's policy") { return .blockedByOrganization }
        if has("only available when using Claude via api.anthropic.com") || has("requires feature-flag evaluation") {
            return .unsupportedConfiguration(message(in: line))
        }
        return line.hasPrefix("Error: ") ? .other(message(in: line)) : nil
    }

    private static func isConnectionTrouble(_ line: String) -> Bool {
        // These come before the server starts, with or without a prefix.
        let checksThatNeedClaude = [
            "Couldn't verify Remote Control eligibility", "Couldn't verify your organization's Remote Control policy",
            "Remote credentials fetch failed",
        ]
        if checksThatNeedClaude.contains(where: line.contains) { return true }
        guard line.hasPrefix("Error: ") else { return false }
        return line.contains("Server unreachable") || line.contains("Couldn't verify your organization's policy")
            || line.contains(/\b(ECONNREFUSED|ECONNRESET|ENOTFOUND|EAI_AGAIN|ETIMEDOUT|ENETUNREACH|EHOSTUNREACH)\b/)
    }

    private static func message(in line: String) -> String {
        String(line.trimmingPrefix("Error: ").prefix(300))
    }
}
