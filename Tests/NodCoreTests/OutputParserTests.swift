import Foundation
import Testing

@testable import NodCore

@Suite struct OutputParserTests {
    @Test func readsLinksFromATypicalStart() throws {
        let lines = [
            "[2026-01-05T09:00:00.977Z] Serving /Users/you/Projects/my-app · Spawn mode: same-dir",
            "[2026-01-05T09:00:00.981Z] Code anywhere with the Claude mobile app or https://claude.ai/code?environment=env_01ABC",
            "[2026-01-05T09:00:02.289Z] Connected · https://claude.ai/code/session_01XYZ?from=cli",
        ]
        let environment = try #require(URL(string: "https://claude.ai/code?environment=env_01ABC"))
        #expect(lines.compactMap(OutputParser.parse) == [.environment(environment), .ready])
    }

    @Test(arguments: [
        ("[2026-01-05T09:00:00.573Z] Reconnecting · retrying in 22.7s · disconnected 0s", ServerEvent.reconnecting),
        ("[2026-01-05T09:00:00.325Z] Ready", .ready),
        ("\u{1B}[32mReady\u{1B}[0m\r", .ready),
    ])
    func readsConnectionState(line: String, expected: ServerEvent) {
        #expect(OutputParser.parse(line: line) == expected)
    }

    @Test(arguments: [
        ("Error: Workspace not trusted. Please run `claude` in /Users/you/app first.", ServerProblem.folderNotTrusted),
        (
            "Error: Workspace not trusted. /Users/you is your home directory, and for security home-directory trust is never saved",
            .homeFolderNotSupported
        ),
        (
            "Remote Control did not start: \"Enable Remote Control?\" got no answer. Run `claude remote-control`",
            .confirmationNeeded
        ),
        ("Error: You must be logged in to use Remote Control.", .notSignedIn),
        (
            "Error: Remote Control requires claude.ai subscription auth. ANTHROPIC_API_KEY is set, so",
            .wrongCredential("ANTHROPIC_API_KEY")
        ),
        (
            "Error: This folder is already served by a terminal `claude remote-control` on this device.",
            .alreadyRunning(pid: nil)
        ),
        (
            "Error: This folder is already served by the Claude app on this device. Turn Remote Control off for it",
            .servedByClaudeApp
        ),
        ("Error: Remote Control is disabled by your organization's policy.", .blockedByOrganization),
    ])
    func recognizesProblemsThatNeedSomeone(line: String, expected: ServerProblem) {
        #expect(OutputParser.parse(line: line) == .problem(expected))
        #expect(expected.needsAction)
    }

    @Test(arguments: [
        "[2026-01-05T09:11:00.538Z] Error: Server unreachable for 11 minutes, giving up.",
        "Error: Couldn't verify your organization's policy for remote control. Check your network.",
        "Error: connect ECONNREFUSED 192.0.2.1:443",
        "Error: getaddrinfo ENOTFOUND api.anthropic.com",
    ])
    func tellsALostConnectionFromAFailure(line: String) {
        #expect(OutputParser.parse(line: line) == .problem(.noConnection))
    }

    @Test(arguments: [
        "Code anywhere with the Claude mobile app or https://claude.ai.example.com/code?environment=env_1",
        "Code anywhere with the Claude mobile app or http://claude.ai/code?environment=env_1",
        "[bridge] omitting requested branch 'main'",
        "",
    ])
    func ignoresForeignLinksAndNoise(line: String) {
        #expect(OutputParser.parse(line: line) == nil)
    }

    @Test func keepsAnUnfinishedLineForLater() {
        var buffer = LineBuffer()
        let bytes = Data("one\ntwo · three\n".utf8)
        let middleOfTheDot = 9
        #expect(buffer.append(bytes.prefix(middleOfTheDot)) == ["one"])
        #expect(buffer.append(bytes.dropFirst(middleOfTheDot)) == ["two · three"])
    }
}
