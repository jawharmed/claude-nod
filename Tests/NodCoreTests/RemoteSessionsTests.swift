import Foundation
import Testing

@testable import NodCore

/// Plays `ssh` and records how it was called.
private actor FakeSSH: CommandRunning {
    private(set) var calls: [[String]] = []
    private var result: CommandResult

    init(status: Int32, output: String = "", errorOutput: String = "") {
        result = CommandResult(status: status, output: Data(output.utf8), errorOutput: Data(errorOutput.utf8))
    }

    func run(
        _ executable: String, _ arguments: [String],
        environment: [String: String]?, directory: String?, timeout: TimeInterval
    ) async throws -> CommandResult {
        calls.append(arguments)
        return result
    }
}

@MainActor
@Suite struct RemoteSessionsTests {
    private func makeRemote(_ ssh: FakeSSH, host: String = "my-server") -> RemoteSessions {
        let remote = RemoteSessions(runner: ssh)
        remote.configure(RemoteHostConfig(isEnabled: true, host: host))
        return remote
    }

    @Test func listsSessionsEvenAfterAGreeting() async {
        let ssh = FakeSSH(status: 0, output: "Welcome!\n[{\"pid\": 5, \"name\": \"Backups\", \"status\": \"idle\"}]\n")
        let remote = makeRemote(ssh)
        await remote.refresh()
        #expect(remote.sessions == [ListedSession(pid: 5, name: "Backups", isIdle: true)])
        #expect(remote.problem == nil)
    }

    @Test(arguments: [
        (255, "you@my-server: Permission denied (publickey).", RemoteProblem.refused),
        (255, "Host key verification failed.", .unknownIdentity),
        (255, "ssh: connect to host my-server port 22: Operation timed out", .unreachable),
        (127, "sh: claude: not found", .claudeNotFound),
        (1, "error: unknown option '--json'", .unreadable),
        (0, "", .unreadable),
    ])
    func explainsWhatWentWrong(status: Int32, message: String, expected: RemoteProblem) async {
        let remote = makeRemote(FakeSSH(status: status, errorOutput: message))
        await remote.refresh()
        #expect(remote.problem == expected)
    }

    @Test(arguments: ["", "-oProxyCommand=touch /tmp/x", "my server", "a\nb"])
    func neverConnectsToAnInvalidHost(host: String) async {
        let ssh = FakeSSH(status: 0, output: "[]")
        await makeRemote(ssh, host: host).refresh()
        #expect(await ssh.calls.isEmpty)
    }

    @Test func openingThePanelAgainDoesNotInsistAfterARefusal() async {
        let ssh = FakeSSH(status: 255, errorOutput: "Permission denied (publickey).")
        var now = Date(timeIntervalSince1970: 0)
        let remote = RemoteSessions(runner: ssh, now: { now })
        remote.configure(RemoteHostConfig(isEnabled: true, host: "my-server"))
        await remote.refreshIfNeeded()
        now += 3600
        await remote.refreshIfNeeded()
        #expect(await ssh.calls.count == 1)
        await remote.refresh()
        #expect(await ssh.calls.count == 2)
    }

    @Test func connectsAtMostTwiceAMinuteByItself() async {
        let ssh = FakeSSH(status: 0, output: "[]")
        var now = Date(timeIntervalSince1970: 0)
        let remote = RemoteSessions(runner: ssh, now: { now })
        remote.configure(RemoteHostConfig(isEnabled: true, host: "my-server"))
        await remote.refreshIfNeeded()
        now += 10
        await remote.refreshIfNeeded()
        #expect(await ssh.calls.count == 1)
        now += 30
        await remote.refreshIfNeeded()
        #expect(await ssh.calls.count == 2)
    }
}
