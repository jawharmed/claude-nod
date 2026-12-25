import Foundation

/// A `claude` ready to serve, with the environment its server needs.
public struct ClaudeInstallation: Equatable, Sendable {
    public let path: String
    public let version: String
    public let environment: [String: String]

    public init(path: String, version: String, environment: [String: String]) {
        self.path = path
        self.version = version
        self.environment = environment
    }
}

public protocol ClaudeProviding: Sendable {
    /// Finds `claude`, then checks its version and sign-in.
    func installation(customPath: String?) async throws(ServerProblem) -> ClaudeInstallation
    /// Names and activity of running sessions, by process.
    func sessionDetails(using installation: ClaudeInstallation) async -> [Int32: SessionDetails]
}

public struct SessionDetails: Equatable, Sendable {
    public let name: String?
    /// `nil` until Claude Code reports it, a few seconds after the session starts.
    public let isIdle: Bool?

    public init(name: String?, isIdle: Bool?) {
        self.name = name
        self.isIdle = isIdle
    }

    private struct Entry: Decodable {
        let pid: Int32?
        let name: String?
        let status: String?
    }

    /// Parses `claude agents --json`, the documented way to read session state from a script.
    static func parse(_ data: Data) -> [Int32: SessionDetails] {
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [:] }
        let pairs = entries.compactMap { entry in
            entry.pid.map { ($0, SessionDetails(name: entry.name, isIdle: entry.status.map { $0 == "idle" })) }
        }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }
}

public struct ClaudeProvider: ClaudeProviding {
    /// First release whose `remote-control` can ask for folder trust in a terminal.
    public static let minimumVersion = "2.1.284"
    /// Copied from the login shell when set. Credentials are left out on purpose.
    static let inheritedVariables = [
        "PATH", "LANG", "LC_ALL", "CLAUDE_CONFIG_DIR",
        "HTTPS_PROXY", "HTTP_PROXY", "NO_PROXY", "https_proxy", "http_proxy", "no_proxy",
        "NODE_EXTRA_CA_CERTS", "SSL_CERT_FILE",
    ]

    private struct AuthStatus: Decodable {
        let loggedIn: Bool
        let authMethod: String?
        let apiKeySource: String?
    }

    private let runner: any CommandRunning
    private let processEnvironment: [String: String]
    private let home: String

    public init(
        runner: any CommandRunning = ProcessRunner(),
        processEnvironment: [String: String] = ProcessInfo.processInfo.environment,
        home: String = NSHomeDirectory()
    ) {
        self.runner = runner
        self.processEnvironment = processEnvironment
        self.home = home
    }

    public func installation(customPath: String?) async throws(ServerProblem) -> ClaudeInstallation {
        let environment = await serverEnvironment()
        guard let path = locate(customPath: customPath, searchPath: environment["PATH"] ?? "") else {
            throw .claudeNotFound
        }
        let output: CommandResult
        do {
            output = try await runner.run(path, ["--version"], environment: environment)
        } catch {
            throw error as? CommandError == .timedOut ? .claudeTooSlow : .claudeNotFound
        }
        guard let version = ReleaseVersion(output.text) else { throw .claudeNotFound }
        guard version >= ReleaseVersion(Self.minimumVersion)! else {
            throw .claudeOutdated(found: version.description, required: Self.minimumVersion)
        }
        try await checkSignIn(path: path, environment: environment)
        return ClaudeInstallation(path: path, version: version.description, environment: environment)
    }

    public func sessionDetails(using installation: ClaudeInstallation) async -> [Int32: SessionDetails] {
        let result = try? await runner.run(
            installation.path, ["agents", "--json"], environment: installation.environment)
        return result.map { SessionDetails.parse($0.output) } ?? [:]
    }

    /// Finds `claude` without checking that it can serve.
    public func path(customPath: String?) async -> String? {
        locate(customPath: customPath, searchPath: await serverEnvironment()["PATH"] ?? "")
    }

    /// An app started from Finder gets a minimal `PATH`. The login shell knows the real one.
    func serverEnvironment() async -> [String: String] {
        var environment = ["HOME": home, "USER": NSUserName(), "LOGNAME": NSUserName(), "LANG": "en_US.UTF-8"]
        let shell = processEnvironment["SHELL"] ?? "/bin/zsh"
        environment["SHELL"] = shell
        let shellVariables = await loginShellVariables(shell: shell)
        for name in Self.inheritedVariables {
            environment[name] = shellVariables[name] ?? environment[name]
        }
        environment["PATH"] = environment["PATH"] ?? "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        return environment
    }

    private func loginShellVariables(shell: String) async -> [String: String] {
        // Many people set PATH in a file only interactive shells read, so ask for one first.
        for flags in [["-i", "-l"], ["-l"]] {
            let result = try? await runner.run(
                shell, flags + ["-c", "/usr/bin/env"], environment: nil, directory: home, timeout: 10)
            let variables = Self.parseEnvironment(result?.text ?? "")
            if variables["PATH"] != nil { return variables }
        }
        return [:]
    }

    static func parseEnvironment(_ text: String) -> [String: String] {
        var variables: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let match = line.wholeMatch(of: /([A-Za-z_][A-Za-z0-9_]*)=(.*)/) else { continue }
            variables[String(match.output.1)] = String(match.output.2)
        }
        return variables
    }

    func locate(customPath: String?, searchPath: String) -> String? {
        if let customPath, !customPath.isEmpty {
            return isExecutable(customPath) ? customPath : nil
        }
        let folders = searchPath.split(separator: ":").map(String.init).filter { $0.hasPrefix("/") }
        let usual = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(home)/.claude/local"]
        return (folders + usual).map { "\($0)/claude" }.first(where: isExecutable)
    }

    private func isExecutable(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            && !isDirectory.boolValue && FileManager.default.isExecutableFile(atPath: path)
    }

    /// The answer also contains an email address. It is neither decoded nor stored.
    private func checkSignIn(path: String, environment: [String: String]) async throws(ServerProblem) {
        guard let result = try? await runner.run(path, ["auth", "status"], environment: environment),
            let status = try? JSONDecoder().decode(AuthStatus.self, from: result.output)
        else { return }  // Unreadable: let the server report the problem itself.
        guard status.loggedIn else { throw .notSignedIn }
        switch status.authMethod {
        case "api_key": throw .wrongCredential(status.apiKeySource ?? "ANTHROPIC_API_KEY")
        case "api_key_helper": throw .wrongCredential("apiKeyHelper")
        case "oauth_token": throw .wrongCredential("CLAUDE_CODE_OAUTH_TOKEN")
        case "third_party": throw .unsupportedConfiguration("third-party provider")
        default: return
        }
    }
}
