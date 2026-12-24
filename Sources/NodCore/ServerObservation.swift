import Foundation

@MainActor
public protocol ObservationToken: AnyObject {
    func cancel()
}

/// Tells when a server starts a child process or exits, without polling.
@MainActor
public protocol ProcessObserving {
    func observe(
        pid: Int32, onFork: @escaping @MainActor () -> Void, onExit: @escaping @MainActor () -> Void
    ) -> any ObservationToken
}

public struct KernelProcessObserver: ProcessObserving {
    public init() {}

    public func observe(
        pid: Int32, onFork: @escaping @MainActor () -> Void, onExit: @escaping @MainActor () -> Void
    ) -> any ObservationToken {
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: [.fork, .exit], queue: .main)
        source.setEventHandler { [unowned source] in
            let event = source.data
            MainActor.assumeIsolated {
                if event.contains(.exit) { onExit() } else { onFork() }
            }
        }
        source.activate()
        return SourceObservation(source)
    }
}

@MainActor
final class SourceObservation: ObservationToken {
    private let source: any DispatchSourceProtocol

    init(_ source: any DispatchSourceProtocol) {
        self.source = source
    }

    func cancel() {
        source.cancel()
    }
}

/// Follows a server's log and hands over complete lines as launchd writes them.
@MainActor
final class LogTail {
    private let handle: FileHandle
    private let onLines: @MainActor ([String]) -> Void
    private var buffer = LineBuffer()
    private var offset: UInt64
    private var source: (any DispatchSourceFileSystemObject)?

    init(file: URL, from offset: UInt64, onLines: @escaping @MainActor ([String]) -> Void) throws {
        handle = try FileHandle(forReadingFrom: file)
        self.offset = offset
        self.onLines = onLines
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: handle.fileDescriptor, eventMask: [.extend, .write], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.readNewLines() }
        }
        // The handle must outlive the source.
        source.setCancelHandler { [handle] in try? handle.close() }
        source.activate()
        self.source = source
    }

    func readNewLines() {
        guard source != nil, let end = try? handle.seekToEnd() else { return }
        if end < offset { offset = 0 }  // The log was trimmed.
        guard end > offset, (try? handle.seek(toOffset: offset)) != nil,
            let data = try? handle.readToEnd()
        else { return }
        offset += UInt64(data.count)
        let lines = buffer.append(data)
        if !lines.isEmpty { onLines(lines) }
    }

    func cancel() {
        source?.cancel()
        source = nil
    }
}
