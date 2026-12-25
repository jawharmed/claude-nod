import Foundation
import Observation

public struct RemoteHostConfig: Codable, Equatable, Sendable {
    public var isEnabled = false
    /// A name from the SSH configuration, or `user@host`.
    public var host = ""

    public init(isEnabled: Bool = false, host: String = "") {
        self.isEnabled = isEnabled
        self.host = host
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        host = try values.decodeIfPresent(String.self, forKey: .host) ?? ""
    }

    /// A leading dash would be read as an option by `ssh`.
    public var hasValidHost: Bool {
        !host.isEmpty && !host.hasPrefix("-") && !host.contains { $0.isWhitespace || $0.isNewline }
    }
}

public enum RemoteProblem: Error, Equatable, Sendable {
    /// SSH needs a password or a passphrase, or the server doesn't accept the key.
    case refused
    /// The server's identity was never approved, or it changed.
    case unknownIdentity
    case unreachable
    case claudeNotFound
    /// Claude Code answered something else than a list of sessions.
    case unreadable
}

/// Asks Claude Code on another computer for its sessions, with the user's own SSH access.
struct RemoteSessionReader: Sendable {
    /// Never asks for anything, opens nothing else, and ignores what an interactive login would start.
    private static let options = [
        "BatchMode=yes", "ConnectTimeout=5", "RequestTTY=no", "RemoteCommand=none", "ClearAllForwardings=yes",
        "ForwardAgent=no", "ForwardX11=no", "PermitLocalCommand=no", "ControlMaster=no", "LogLevel=ERROR",
    ]
    /// SSH gives commands a short `PATH`, without the usual places of `claude`. Always this exact text.
    private static let command =
        #"/bin/sh -c 'PATH="$HOME/.local/bin:$HOME/.claude/local:/opt/homebrew/bin:/usr/local/bin:$PATH" exec claude agents --json'"#

    let runner: any CommandRunning

    func sessions(on host: String) async throws(RemoteProblem) -> [ListedSession] {
        let arguments = Self.options.flatMap { ["-o", $0] } + ["--", host, Self.command]
        guard let result = try? await runner.run("/usr/bin/ssh", arguments) else { throw .unreachable }
        switch result.status {
        case 0: break
        case 126, 127: throw .claudeNotFound
        case 255: throw Self.connectionProblem(String(decoding: result.errorOutput, as: UTF8.self))
        default: throw .unreadable
        }
        // A login file may print something first.
        guard let sessions = ListedSession.parse(result.output.drop { $0 != UInt8(ascii: "[") }) else {
            throw .unreadable
        }
        return sessions
    }

    private static func connectionProblem(_ message: String) -> RemoteProblem {
        if message.contains("Host key verification failed") { return .unknownIdentity }
        if message.contains("Permission denied") || message.contains("Too many authentication failures") {
            return .refused
        }
        return .unreachable
    }
}

/// The sessions of one other computer, read when the panel opens.
@MainActor
@Observable
public final class RemoteSessions {
    /// Closing and opening the panel again shouldn't connect each time.
    private static let minimumInterval: TimeInterval = 30

    public private(set) var sessions: [ListedSession] = []
    public private(set) var problem: RemoteProblem?
    public private(set) var isChecking = false
    /// `nil` before the first answer.
    public private(set) var checkedAt: Date?

    @ObservationIgnored private var config = RemoteHostConfig()
    @ObservationIgnored private let reader: RemoteSessionReader
    @ObservationIgnored private let now: @MainActor () -> Date

    public init(runner: any CommandRunning = ProcessRunner(), now: @escaping @MainActor () -> Date = { .now }) {
        reader = RemoteSessionReader(runner: runner)
        self.now = now
    }

    /// Connects to nothing: the next opening of the panel does.
    public func configure(_ newConfig: RemoteHostConfig) {
        guard newConfig != config else { return }
        config = newConfig
        (sessions, problem, checkedAt) = ([], nil, nil)
    }

    /// Doesn't insist after a refusal: some servers block an address that fails too often.
    public func refreshIfNeeded() async {
        if problem == .refused || problem == .unknownIdentity { return }
        if let checkedAt, now().timeIntervalSince(checkedAt) < Self.minimumInterval { return }
        await refresh()
    }

    public func refresh() async {
        guard config.isEnabled, config.hasValidHost, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        let asked = config
        let answer: Result<[ListedSession], RemoteProblem>
        do throws(RemoteProblem) {
            answer = .success(try await reader.sessions(on: asked.host))
        } catch {
            answer = .failure(error)
        }
        guard config == asked else { return }  // The settings changed meanwhile.
        checkedAt = now()
        switch answer {
        case .success(let found): (sessions, problem) = (found, nil)
        case .failure(let reason): (sessions, problem) = ([], reason)
        }
    }

    #if DEBUG
        public func showDemo(_ demo: [ListedSession]) { (sessions, checkedAt) = (demo, now()) }
    #endif
}
