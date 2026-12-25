import Foundation
import Testing

@testable import NodCore

@Suite struct RestartPolicyTests {
    @Test func waitsLongerEachTimeThenGivesUp() {
        var policy = RestartPolicy()
        let decisions = (0..<5).map { _ in policy.recordFailure(ranFor: 1) }
        #expect(
            decisions == [
                .retry(after: 5), .retry(after: 15), .retry(after: 60), .retry(after: 180), .giveUp,
            ])
    }

    @Test func aLongHealthyRunStartsOver() {
        var policy = RestartPolicy()
        for _ in 0..<4 { _ = policy.recordFailure(ranFor: 1) }
        #expect(policy.recordFailure(ranFor: RestartPolicy.healthyRun) == .retry(after: 5))
    }
}

@Suite struct PowerPlanTests {
    @Test(arguments: [
        (BatteryPolicy.unchanged, true, true, false),
        (.allowSleep, true, false, false),
        (.stopServers, true, false, true),
        (.stopServers, false, true, false),
        (.allowSleep, false, true, false),
    ])
    func followsTheBatterySetting(policy: BatteryPolicy, onBattery: Bool, holds: Bool, pauses: Bool) {
        let plan = PowerPlan(policy: policy, preventsSleep: true, isOnBattery: onBattery, hasRunningServer: true)
        #expect(plan.holdsSleepAssertion == holds)
        #expect(plan.pausesServers == pauses)
    }

    @Test func letsTheMacSleepWhenNothingRuns() {
        let plan = PowerPlan(policy: .unchanged, preventsSleep: true, isOnBattery: false, hasRunningServer: false)
        #expect(!plan.holdsSleepAssertion)
    }
}

@Suite struct FolderPolicyTests {
    private let temporary: TemporaryFolder
    private let root: String
    private let policy: FolderPolicy

    init() throws {
        temporary = try TemporaryFolder()
        root = try temporary.makeFolder("projects")
        try temporary.makeFolder("projects/my-app/src")
        try temporary.makeFolder("projects-private/secret")
        policy = FolderPolicy(config: CommandConfig(isEnabled: true, roots: [root]))
    }

    @Test(arguments: ["my-app", "./my-app/", "my-app/src/..", "MY-APP"])
    func opensASubfolder(path: String) throws {
        #expect(try policy.resolve(path, from: root) == "\(root)/my-app")
    }

    @Test func findsAProjectByNameFromAnywhere() throws {
        #expect(try policy.resolve("my-app", from: "/usr") == "\(root)/my-app")
    }

    @Test(arguments: ["..", ".", "../projects-private/secret", "my-app/../../projects-private", "/", "/usr", "~"])
    func refusesEverythingOutside(path: String) {
        #expect(throws: FolderPolicy.Violation.outsideRoots(path)) { try policy.resolve(path, from: root) }
    }

    @Test func refusesALinkThatLeavesTheRoot() throws {
        try FileManager.default.createSymbolicLink(
            atPath: "\(root)/shortcut", withDestinationPath: temporary.url.appending(path: "projects-private").path)
        #expect(throws: FolderPolicy.Violation.outsideRoots("shortcut/secret")) {
            try policy.resolve("shortcut/secret", from: root)
        }
    }

    @Test func followsARootThatIsItselfALink() throws {
        let link = temporary.url.appending(path: "link").path
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: root)
        let linked = FolderPolicy(config: CommandConfig(isEnabled: true, roots: [link]))
        #expect(try linked.resolve("\(link)/my-app", from: "/") == "\(root)/my-app")
    }

    @Test func refusesFilesAndMissingFolders() throws {
        try Data().write(to: URL(filePath: "\(root)/notes.txt"))
        for path in ["notes.txt", "missing"] {
            #expect(throws: FolderPolicy.Violation.noSuchFolder(path)) { try policy.resolve(path, from: root) }
        }
    }

    @Test func aRootMustNotHoldTheHomeFolder() throws {
        let home = try temporary.makeFolder("projects")
        #expect(FolderPolicy.isTooBroad("/", home: home))
        #expect(FolderPolicy.isTooBroad(temporary.url.path, home: home))
        #expect(FolderPolicy.isTooBroad(home, home: home))
        #expect(!FolderPolicy.isTooBroad("\(home)/my-app", home: home))
    }

    @Test func staysClosedUntilEnabled() {
        let disabled = FolderPolicy(config: CommandConfig(isEnabled: false, roots: [root]))
        #expect(throws: FolderPolicy.Violation.disabled) { try disabled.resolve("my-app", from: root) }
    }
}
