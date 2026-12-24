import Darwin
import Foundation

public struct SessionProcess: Equatable, Sendable {
    public let pid: Int32
    public let sessionID: String
    public let startedAt: Date

    public init(pid: Int32, sessionID: String, startedAt: Date) {
        self.pid = pid
        self.sessionID = sessionID
        self.startedAt = startedAt
    }
}

public struct ServerProcess: Equatable, Sendable {
    public let pid: Int32
    public let directory: String

    public init(pid: Int32, directory: String) {
        self.pid = pid
        self.directory = directory
    }
}

/// Reads the process table. Everything here is limited to the current user's processes.
public protocol ProcessInspecting: Sendable {
    func remoteControlServers() -> [ServerProcess]
    func sessions(ofServer pid: Int32) -> [SessionProcess]
    /// Memory of a process and everything it started, as Activity Monitor counts it.
    func memory(ofTree pid: Int32) -> UInt64
    func processorTime(ofTree pid: Int32) -> TimeInterval
    func startDate(of pid: Int32) -> Date?
}

public struct ProcessInspector: ProcessInspecting {
    public init() {}

    public func remoteControlServers() -> [ServerProcess] {
        allProcesses().compactMap { pid in
            guard Self.isRemoteControlServer(arguments: arguments(of: pid)), let directory = directory(of: pid)
            else { return nil }
            return ServerProcess(pid: pid, directory: directory)
        }
    }

    public func sessions(ofServer pid: Int32) -> [SessionProcess] {
        children(of: pid).compactMap { child in
            guard let id = Self.sessionID(inArguments: arguments(of: child)) else { return nil }
            return SessionProcess(pid: child, sessionID: id, startedAt: startDate(of: child) ?? .now)
        }
    }

    public func memory(ofTree pid: Int32) -> UInt64 {
        tree(from: pid).reduce(0) { $0 + (usage(of: $1)?.ri_phys_footprint ?? 0) }
    }

    public func processorTime(ofTree pid: Int32) -> TimeInterval {
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        let ticks = tree(from: pid).reduce(UInt64(0)) { total, pid in
            guard let usage = usage(of: pid) else { return total }
            return total + usage.ri_user_time + usage.ri_system_time
        }
        return Double(ticks) * Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000
    }

    public func startDate(of pid: Int32) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
    }

    // MARK: - Recognizing Claude Code

    /// `claude remote-control`, its `rc` alias, and the npm form `node …/claude remote-control`.
    static func isRemoteControlServer(arguments: [String]) -> Bool {
        guard
            let program = arguments.prefix(2).firstIndex(where: {
                $0.split(separator: "/").last == "claude" || $0.contains("/claude/versions/")
                    || $0.contains("/claude-code/")
            })
        else { return false }
        let command = arguments.dropFirst(program + 1).first { !$0.hasPrefix("-") }
        return command == "remote-control" || command == "rc"
    }

    /// A server passes each session's ID to its child process. `cse_X` there is `session_X` in URLs.
    static func sessionID(inArguments arguments: [String]) -> String? {
        guard let flag = arguments.firstIndex(of: "--session-id"), flag + 1 < arguments.count else { return nil }
        let value = arguments[flag + 1]
        guard let match = value.wholeMatch(of: /(?:cse|session)_([A-Za-z0-9]+)/) else { return nil }
        return "session_\(match.output.1)"
    }

    // MARK: - System calls

    private func allProcesses() -> [Int32] {
        let uid = getuid()
        let capacity = Int(proc_listpids(UInt32(PROC_UID_ONLY), uid, nil, 0)) / MemoryLayout<Int32>.size
        guard capacity > 0 else { return [] }
        var pids = [Int32](repeating: 0, count: capacity + 64)
        let bytes = proc_listpids(
            UInt32(PROC_UID_ONLY), uid, &pids, Int32(pids.count * MemoryLayout<Int32>.size))
        return pids.prefix(max(0, Int(bytes)) / MemoryLayout<Int32>.size).filter { $0 > 0 }
    }

    private func children(of pid: Int32) -> [Int32] {
        var pids = [Int32](repeating: 0, count: 256)
        let count = proc_listchildpids(pid, &pids, Int32(pids.count * MemoryLayout<Int32>.size))
        return pids.prefix(max(0, min(Int(count), pids.count))).filter { $0 > 0 }
    }

    private func tree(from root: Int32) -> [Int32] {
        var found = [root]
        var next = 0
        while next < found.count {
            found += children(of: found[next]).filter { !found.contains($0) }
            next += 1
        }
        return found
    }

    private func usage(of pid: Int32) -> rusage_info_v4? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? info : nil
    }

    private func directory(of pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafeBytes(of: &info.pvi_cdir.vip_path) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    /// Reads only the arguments. The environment that follows them in the buffer is never decoded.
    private func arguments(of pid: Int32) -> [String] {
        var query = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&query, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&query, 3, &buffer, &size, nil, 0) == 0 else { return [] }
        return Self.decodeArguments(buffer.prefix(size))
    }

    /// Layout: argument count, executable path, padding zeros, then the arguments.
    static func decodeArguments(_ buffer: ArraySlice<UInt8>) -> [String] {
        let header = MemoryLayout<Int32>.size
        guard buffer.count > header else { return [] }
        let count = buffer.prefix(header).withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) }
        var rest = buffer.dropFirst(header).drop { $0 != 0 }.drop { $0 == 0 }
        var arguments: [String] = []
        while arguments.count < count, !rest.isEmpty {
            let argument = rest.prefix { $0 != 0 }
            arguments.append(String(decoding: argument, as: UTF8.self))
            rest = rest.dropFirst(argument.count + 1)
        }
        return arguments
    }
}
