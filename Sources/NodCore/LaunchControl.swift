import Foundation

public struct LaunchError: Error, Equatable {
    public let message: String

    public init(message: String) {
        self.message = message
    }
}

public protocol LaunchControl: Sendable {
    func load(_ propertyList: URL) async throws
    func start(_ label: String) async throws
    /// Stops the server if needed, then forgets it.
    func unload(_ label: String) async throws
    /// `nil` when launchd doesn't know this label.
    func status(_ label: String) async -> LaunchStatus?
}

public struct LaunchStatus: Equatable, Sendable {
    public let pid: Int32?
    public let lastExitWasClean: Bool

    public init(pid: Int32?, lastExitWasClean: Bool = false) {
        self.pid = pid
        self.lastExitWasClean = lastExitWasClean
    }

    /// Parses `launchctl list <label>`, whose output is a property list in the old text format.
    static func parse(_ text: String) -> LaunchStatus {
        LaunchStatus(
            pid: text.firstMatch(of: /"PID" = (\d+);/).flatMap { Int32($0.output.1) },
            lastExitWasClean: text.contains("\"LastExitStatus\" = 0;")
        )
    }
}

public struct Launchctl: LaunchControl {
    private static let tool = "/bin/launchctl"
    private static let operationInProgress: Int32 = 37
    private let runner: any CommandRunning
    private let domain = "gui/\(getuid())"

    public init(runner: any CommandRunning = ProcessRunner()) {
        self.runner = runner
    }

    public func load(_ propertyList: URL) async throws {
        // launchd can still be tearing down a previous copy of the job.
        for attempt in 1...20 {
            let result = try await runner.run(Self.tool, ["bootstrap", domain, propertyList.path])
            if result.status == 0 { return }
            guard result.status == Self.operationInProgress || result.status == 5, attempt < 20 else {
                throw LaunchError(message: Self.message(from: result))
            }
            try await Task.sleep(for: .milliseconds(250))
        }
    }

    public func start(_ label: String) async throws {
        try await perform(["kickstart", "\(domain)/\(label)"])
    }

    public func unload(_ label: String) async throws {
        // launchd answers "in progress" while the server closes its sessions, and "no such process" (3)
        // when there is nothing left to stop.
        try await perform(["bootout", "\(domain)/\(label)"], accepting: [0, 3, Self.operationInProgress])
    }

    public func status(_ label: String) async -> LaunchStatus? {
        guard let result = try? await runner.run(Self.tool, ["list", label]), result.status == 0 else { return nil }
        return LaunchStatus.parse(result.text)
    }

    private func perform(_ arguments: [String], accepting accepted: Set<Int32> = [0]) async throws {
        let result = try await runner.run(Self.tool, arguments)
        guard accepted.contains(result.status) else { throw LaunchError(message: Self.message(from: result)) }
    }

    private static func message(from result: CommandResult) -> String {
        let text = String(decoding: result.errorOutput, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "launchctl exited with status \(result.status)" : text
    }
}
