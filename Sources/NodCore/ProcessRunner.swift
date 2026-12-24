import Foundation

public struct CommandResult: Sendable, Equatable {
    public let status: Int32
    public let output: Data
    public let errorOutput: Data

    public init(status: Int32, output: Data, errorOutput: Data = Data()) {
        self.status = status
        self.output = output
        self.errorOutput = errorOutput
    }

    public var text: String { String(decoding: output, as: UTF8.self) }
}

public enum CommandError: Error, Equatable {
    case timedOut
}

/// Runs short-lived tools. Takes an argument array, never a shell string.
public protocol CommandRunning: Sendable {
    func run(
        _ executable: String, _ arguments: [String],
        environment: [String: String]?, directory: String?, timeout: TimeInterval
    ) async throws -> CommandResult
}

extension CommandRunning {
    public func run(
        _ executable: String, _ arguments: [String],
        environment: [String: String]? = nil, directory: String? = nil
    ) async throws -> CommandResult {
        try await run(executable, arguments, environment: environment, directory: directory, timeout: 15)
    }
}

public struct ProcessRunner: CommandRunning {
    public init() {}

    public func run(
        _ executable: String, _ arguments: [String],
        environment: [String: String]?, directory: String?, timeout: TimeInterval
    ) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(
                    with: Result {
                        try Self.runBlocking(
                            executable, arguments, environment: environment, directory: directory, timeout: timeout)
                    })
            }
        }
    }

    /// Output goes to unlinked temporary files, so a chatty tool can't fill a pipe and hang,
    /// and a grandchild that keeps the descriptor open can't delay the result.
    private static func runBlocking(
        _ executable: String, _ arguments: [String],
        environment: [String: String]?, directory: String?, timeout: TimeInterval
    ) throws -> CommandResult {
        let output = try temporaryHandle()
        let errorOutput = try temporaryHandle()
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        if let environment { process.environment = environment }
        if let directory { process.currentDirectoryURL = URL(filePath: directory, directoryHint: .isDirectory) }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errorOutput

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            if finished.wait(timeout: .now() + 1) == .timedOut { kill(process.processIdentifier, SIGKILL) }
            throw CommandError.timedOut
        }
        return CommandResult(
            status: process.terminationStatus,
            output: try contents(of: output),
            errorOutput: try contents(of: errorOutput)
        )
    }

    private static func temporaryHandle() throws -> FileHandle {
        var template = Array(NSTemporaryDirectory().appending("claude-nod.XXXXXX").utf8CString)
        let descriptor = mkstemp(&template)
        guard descriptor >= 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
        unlink(template)
        return FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    private static func contents(of handle: FileHandle) throws -> Data {
        try handle.seek(toOffset: 0)
        return try handle.readToEnd() ?? Data()
    }
}
