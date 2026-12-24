import Foundation
import Testing

@testable import NodCore

/// Uses the real launchd with the fake `claude`. Needs a logged-in graphical session.
@MainActor
@Suite(
    .enabled(if: ProcessInfo.processInfo.environment["NOD_LAUNCHD_TESTS"] == "1"), .timeLimit(.minutes(2)))
struct LaunchdTests {
    @Test func survivesACrashAndStopsEverythingItStarted() async throws {
        let temporary = try TemporaryFolder()
        let paths = AppPaths(
            support: temporary.url.appending(path: "support"), logs: temporary.url.appending(path: "logs"),
            launchAgents: temporary.url.appending(path: "agents"),
            labelPrefix: "io.github.jawharmed.claude-nod-test.server.")
        try paths.prepare()
        var config = AppConfig()
        config.claudePath = try temporary.installFakeClaude()
        config.folders = [FolderConfig(path: try temporary.makeFolder("my \"app\" & co"))]
        let id = config.folders[0].id
        let dependencies = ServerManager.Dependencies(paths: paths)

        var beforeCrash: ServerManager? = ServerManager(config: config, dependencies: dependencies)
        await beforeCrash?.start(id)
        #expect(await waitUntil(20) { beforeCrash?.state(of: id).sessions.count == 1 })
        let original = try #require(beforeCrash?.state(of: id))
        #expect(original.phase == .running)
        #expect(original.memory > 0)
        #expect(original.sessions.first?.id == "session_FAKE1")

        // The app disappears. Its successor must take the same server back, not start another.
        beforeCrash = nil
        let manager = ServerManager(config: config, dependencies: dependencies)
        await manager.resume()
        #expect(manager.state(of: id).pid == original.pid)
        #expect(manager.state(of: id).environmentURL != nil)

        // The server is killed: launchd cleans up its sessions and the app relaunches it.
        let firstPID = try #require(original.pid)
        let firstSession = try #require(original.sessions.first?.pid)
        kill(firstPID, SIGKILL)
        #expect(
            await waitUntil(20) {
                let state = manager.state(of: id)
                return state.phase == .running && state.pid != nil && state.pid != firstPID
            })
        #expect(kill(firstSession, 0) != 0)

        let secondPID = try #require(manager.state(of: id).pid)
        await manager.stop(id)
        #expect(kill(secondPID, 0) != 0)
        #expect(await Launchctl().status(paths.label(for: id)) == nil)
    }
}
