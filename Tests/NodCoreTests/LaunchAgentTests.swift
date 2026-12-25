import Foundation
import Testing

@testable import NodCore

@Suite struct LaunchAgentTests {
    private func contents(of folder: FolderConfig) throws -> [String: Any] {
        let agent = LaunchAgent(
            label: "test.label", folder: folder, claudePath: "/opt/claude",
            environment: ["PATH": "/usr/bin"], logFile: URL(filePath: "/tmp/server.log"))
        let data = try agent.propertyList()
        return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func asksForManualApprovalByDefault() throws {
        let plist = try contents(of: FolderConfig(path: "/Projects/my-app"))
        #expect(
            plist["ProgramArguments"] as? [String] == [
                "/opt/claude", "remote-control", "--permission-mode", "default", "--spawn", "same-dir",
                "--capacity", "32", "--remote-control-session-name-prefix=my-app",
            ])
    }

    @Test func singleSessionModeHasNoCapacity() throws {
        let plist = try contents(of: FolderConfig(path: "/Projects/my-app", spawnMode: .singleSession))
        let arguments = try #require(plist["ProgramArguments"] as? [String])
        #expect(arguments.contains("session"))
        #expect(!arguments.contains("--capacity"))
    }

    @Test func keepsHostileTextAsOneArgument() throws {
        let folder = FolderConfig(path: "/Projects/a \"b\" $(touch x) & <c>", namePrefix: "--name; rm -rf ~")
        let plist = try contents(of: folder)
        #expect(plist["WorkingDirectory"] as? String == folder.path)
        let arguments = try #require(plist["ProgramArguments"] as? [String])
        #expect(arguments.last == "--remote-control-session-name-prefix=--name; rm -rf ~")
    }

    @Test func launchdNeverStartsAServerByItself() throws {
        let plist = try contents(of: FolderConfig(path: "/Projects/my-app"))
        #expect(plist["RunAtLoad"] as? Bool == false)
        #expect(plist["KeepAlive"] as? Bool == false)
    }

    /// A private umask reached every session: files made by Claude were unreadable by a web server.
    @Test func leavesThePermissionsOfNewFilesAlone() throws {
        #expect(try contents(of: FolderConfig(path: "/Projects/my-app"))["Umask"] == nil)
    }

    @Test func onlyTheUserCanReadTheFile() throws {
        let temporary = try TemporaryFolder()
        let file = temporary.url.appending(path: "agent.plist")
        try LaunchAgent(
            label: "test", folder: FolderConfig(path: "/a"), claudePath: "/claude", environment: [:],
            logFile: URL(filePath: "/tmp/a.log")
        ).write(to: file)
        #expect(try permissions(of: file) == 0o600)
    }
}
