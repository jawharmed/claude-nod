import Foundation
import Testing

@testable import NodCore

@Suite struct ProcessInspectorTests {
    @Test(arguments: [
        (["claude", "remote-control", "--spawn", "same-dir"], true),
        (["/Users/you/.local/bin/claude", "rc"], true),
        (["node", "/opt/homebrew/bin/claude", "--verbose", "remote-control"], true),
        (["claude", "--resume"], false),
        (["claude", "explain the rc command"], false),
        (["vim", "remote-control"], false),
        ([], false),
    ])
    func recognizesServers(arguments: [String], expected: Bool) {
        #expect(ProcessInspector.isRemoteControlServer(arguments: arguments) == expected)
    }

    @Test func readsTheSessionIdentifier() {
        #expect(ProcessInspector.sessionID(inArguments: ["claude", "--session-id", "cse_01AB"]) == "session_01AB")
        #expect(ProcessInspector.sessionID(inArguments: ["claude", "--session-id"]) == nil)
        #expect(ProcessInspector.sessionID(inArguments: ["claude", "--session-id", "cse_1/../x"]) == nil)
    }

    @Test func neverReadsPastTheArguments() {
        var buffer = withUnsafeBytes(of: Int32(2)) { Array($0) }
        buffer += Array("/bin/claude\0\0\0claude\0rc\0SECRET=1\0".utf8)
        #expect(ProcessInspector.decodeArguments(buffer[...]) == ["claude", "rc"])
    }
}

@Suite struct ClaudeProviderTests {
    private let temporary: TemporaryFolder

    init() throws {
        temporary = try TemporaryFolder()
    }

    private func provider() -> ClaudeProvider {
        ClaudeProvider(processEnvironment: ["SHELL": "/bin/sh"], home: temporary.url.path)
    }

    @Test func acceptsAWorkingInstallation() async throws {
        let path = try temporary.installFakeClaude()
        let installation = try await provider().installation(customPath: path)
        #expect(installation.version == "2.1.357")
        #expect(installation.environment["PATH"]?.contains("/usr/bin") == true)
    }

    @Test(arguments: [
        ("old", ServerProblem.claudeOutdated(found: "2.1.100", required: ClaudeProvider.minimumVersion)),
        ("signed-out", .notSignedIn),
        ("api-key", .wrongCredential("ANTHROPIC_API_KEY")),
    ])
    func explainsWhatIsWrong(mode: String, expected: ServerProblem) async throws {
        let path = try temporary.installFakeClaude(mode: mode)
        await #expect(throws: expected) { try await provider().installation(customPath: path) }
    }

    @Test func reportsAMissingClaude() async {
        await #expect(throws: ServerProblem.claudeNotFound) {
            try await provider().installation(customPath: "/nowhere/claude")
        }
    }

    @Test func leavesCredentialsOutOfTheServer() async throws {
        // A login shell that exports an API key next to its PATH.
        let shell = temporary.url.appending(path: "shell")
        try Data("#!/bin/sh\nexport PATH=/custom:/usr/bin ANTHROPIC_API_KEY=secret\n/usr/bin/env\n".utf8)
            .write(to: shell)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shell.path)
        let provider = ClaudeProvider(processEnvironment: ["SHELL": shell.path], home: temporary.url.path)
        let environment = await provider.serverEnvironment()
        #expect(environment["PATH"] == "/custom:/usr/bin")
        #expect(environment["ANTHROPIC_API_KEY"] == nil)
    }

    @Test func readsSessionNamesAndActivity() {
        let json = """
            [{"pid": 10, "name": "Fix login", "status": "busy", "cwd": "/a/my-app", "startedAt": 1000500},
             {"pid": 10, "name": "same process"}, {"pid": 11, "status": "idle"},
             {"pid": 12, "name": "just started"}, {"name": "no process"}]
            """
        #expect(
            ListedSession.parse(Data(json.utf8)) == [
                ListedSession(
                    pid: 10, name: "Fix login", directory: "/a/my-app",
                    startedAt: Date(timeIntervalSince1970: 1000.5), isIdle: false),
                ListedSession(pid: 11, isIdle: true),
                ListedSession(pid: 12, name: "just started"),
            ])
        #expect(ListedSession.parse(Data("error: unknown option".utf8)) == nil)
    }
}

@Suite struct ProcessRunnerTests {
    @Test func stopsAToolThatHangs() async {
        await #expect(throws: CommandError.timedOut) {
            try await ProcessRunner().run("/bin/sleep", ["30"], environment: nil, directory: nil, timeout: 0.2)
        }
    }

    @Test func passesArgumentsWithoutAShell() async throws {
        let result = try await ProcessRunner().run("/bin/echo", ["$(whoami)", "a b"])
        #expect(result.text == "$(whoami) a b\n")
    }
}

@Suite struct ControlSocketTests {
    @Test func carriesARequestAndItsAnswer() async throws {
        let temporary = try TemporaryFolder()
        let socket = temporary.url.appending(path: "nod.sock")
        let server = try ControlServer(socket: socket) { request in
            ControlResponse(succeeded: true, message: "\(request.action.rawValue) \(request.folder ?? "")")
        }
        #expect(try permissions(of: socket) == 0o600)
        let request = ControlRequest(action: .start, folder: "my-app", directory: "/")
        let response = try await Task.detached { try ControlClient.send(request, to: socket) }.value
        #expect(response == ControlResponse(succeeded: true, message: "start my-app"))

        server.stop()
        #expect(throws: (any Error).self) { try ControlClient.send(request, to: socket) }
    }

    @Test func waitsForAnAppThatOpensAfterACrash() async throws {
        let temporary = try TemporaryFolder()
        let socket = temporary.url.appending(path: "nod.sock")
        try leaveAStaleSocket(at: socket)
        let request = ControlRequest(action: .status, directory: "/")
        #expect {
            try ControlClient.send(request, to: socket)
        } throws: {
            ControlClient.isNobodyListening($0)
        }

        let answer = Task.detached { try ControlClient.send(request, to: socket, waitingUpTo: 5) }
        try await Task.sleep(for: .milliseconds(300))
        let server = try ControlServer(socket: socket) { _ in ControlResponse(succeeded: true, message: "ready") }
        #expect(try await answer.value.message == "ready")
        server.stop()
    }

    /// Closing a bound socket leaves its file, as a crash does.
    private func leaveAStaleSocket(at url: URL) throws {
        let descriptor = try ControlSocket.open()
        defer { close(descriptor) }
        let address = try ControlSocket.address(for: url.path)
        #expect(ControlSocket.withAddress(address) { bind(descriptor, $0, $1) } == 0)
    }
}
