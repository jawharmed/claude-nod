import Foundation

/// A private Unix socket between the `nod` command and the app. Nothing listens on the network.
enum ControlSocket {
    static let maximumMessage = 16 * 1024

    static func address(for path: String) throws -> sockaddr_un {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { throw POSIXError(.ENAMETOOLONG) }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        return address
    }

    static func open() throws -> Int32 {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw lastError() }
        ignoreBrokenPipe(on: descriptor)
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        return descriptor
    }

    /// The other side may leave before the answer. That must not end the app.
    static func ignoreBrokenPipe(on descriptor: Int32) {
        var enabled: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size))
    }

    static func setTimeout(_ seconds: Int, on descriptor: Int32) {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        let size = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, size)
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &timeout, size)
    }

    /// Messages are one JSON object followed by a newline.
    static func readMessage(from descriptor: Int32) throws -> Data {
        var message = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while message.count < maximumMessage {
            let count = read(descriptor, &chunk, chunk.count)
            guard count >= 0 else { throw lastError() }
            message.append(contentsOf: chunk.prefix(count))
            if count == 0 || message.last == UInt8(ascii: "\n") { return message }
        }
        throw POSIXError(.EMSGSIZE)
    }

    static func write(_ message: some Encodable, to descriptor: Int32) throws {
        let data = try JSONEncoder().encode(message) + Data("\n".utf8)
        try data.withUnsafeBytes { bytes in
            var sent = 0
            while sent < bytes.count {
                let count = Darwin.write(descriptor, bytes.baseAddress! + sent, bytes.count - sent)
                guard count > 0 else { throw lastError() }
                sent += count
            }
        }
    }

    static func lastError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    static func withAddress<Result>(
        _ address: sockaddr_un, _ body: (UnsafePointer<sockaddr>, socklen_t) -> Result
    ) -> Result {
        withUnsafePointer(to: address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                body($0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }
}

public enum ControlClient {
    /// Longer than the slowest start, so a request is never abandoned while the app works on it.
    private static let answerTimeout = 110

    /// The app isn't running, or isn't ready yet. A crash leaves the socket's file behind.
    public static func isNobodyListening(_ error: any Error) -> Bool {
        [.ENOENT, .ECONNREFUSED].contains((error as? POSIXError)?.code)
    }

    /// Gives an app that is opening the time to listen. The request itself is sent only once.
    public static func send(
        _ request: ControlRequest, to socket: URL, waitingUpTo patience: TimeInterval
    ) throws -> ControlResponse {
        let deadline = Date.now.addingTimeInterval(patience)
        while true {
            do {
                return try send(request, to: socket)
            } catch {
                guard isNobodyListening(error), Date.now < deadline else { throw error }
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
    }

    /// Blocks until the app answers. Meant for the command-line tool.
    public static func send(_ request: ControlRequest, to socket: URL) throws -> ControlResponse {
        let descriptor = try ControlSocket.open()
        defer { close(descriptor) }
        ControlSocket.setTimeout(answerTimeout, on: descriptor)
        let address = try ControlSocket.address(for: socket.path)
        guard ControlSocket.withAddress(address, { connect(descriptor, $0, $1) }) == 0 else {
            throw ControlSocket.lastError()
        }
        try ControlSocket.write(request, to: descriptor)
        return try JSONDecoder().decode(ControlResponse.self, from: ControlSocket.readMessage(from: descriptor))
    }
}

/// Answers `nod` while the command is enabled.
public final class ControlServer: Sendable {
    public typealias Handler = @Sendable (ControlRequest) async -> ControlResponse

    private let source: any DispatchSourceRead
    private let path: String

    public init(socket: URL, handler: @escaping Handler) throws {
        path = socket.path
        let address = try ControlSocket.address(for: path)
        let descriptor = try ControlSocket.open()
        unlink(path)
        guard ControlSocket.withAddress(address, { bind(descriptor, $0, $1) }) == 0,
            chmod(path, 0o600) == 0, listen(descriptor, 8) == 0
        else {
            let error = ControlSocket.lastError()
            close(descriptor)
            throw error
        }
        source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: .global(qos: .utility))
        source.setCancelHandler { close(descriptor) }
        source.setEventHandler {
            let client = accept(descriptor, nil, nil)
            guard client >= 0 else { return }
            Self.serve(client, handler: handler)
        }
        source.activate()
    }

    public func stop() {
        guard !source.isCancelled else { return }
        source.cancel()
        unlink(path)
    }

    private static func serve(_ client: Int32, handler: @escaping Handler) {
        ControlSocket.setTimeout(5, on: client)
        ControlSocket.ignoreBrokenPipe(on: client)
        var user = uid_t.max
        var group = gid_t.max
        guard getpeereid(client, &user, &group) == 0, user == getuid(),
            let data = try? ControlSocket.readMessage(from: client),
            let request = try? JSONDecoder().decode(ControlRequest.self, from: data)
        else {
            close(client)
            return
        }
        Task {
            let response = await handler(request)
            try? ControlSocket.write(response, to: client)
            close(client)
        }
    }
}
