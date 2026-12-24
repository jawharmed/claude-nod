import Foundation

public enum ServerPhase: Equatable, Sendable {
    case stopped
    case starting
    case running
    /// The server is up but lost its connection. It gives up after about 10 minutes.
    case reconnecting
    case stopping
    case waitingForNetwork
    case pausedOnBattery
    case retrying(at: Date)
    case failed(ServerProblem)

    public var isUp: Bool { self == .running || self == .reconnecting }

    /// The user asked for this server and doesn't need to do anything.
    public var isEngaged: Bool {
        switch self {
        case .stopped, .failed: false
        default: true
        }
    }
}

public struct Session: Identifiable, Equatable, Sendable {
    public let id: String
    public let pid: Int32
    public let startedAt: Date
    public var name: String?
    public var isIdle: Bool?
    public var memory: UInt64

    public init(id: String, pid: Int32, startedAt: Date, name: String? = nil, isIdle: Bool? = nil, memory: UInt64 = 0) {
        self.id = id
        self.pid = pid
        self.startedAt = startedAt
        self.name = name
        self.isIdle = isIdle
        self.memory = memory
    }

    public var url: URL? { URL(string: "https://claude.ai/code/\(id)") }
}

public struct ServerState: Equatable, Sendable {
    public var phase = ServerPhase.stopped
    public var pid: Int32?
    public var startedAt: Date?
    public var environmentURL: URL?
    public var sessions: [Session] = []
    public var memory: UInt64 = 0

    public init() {}

    /// The page to open on a phone: the newest session, or the folder itself.
    public var link: URL? {
        phase.isUp ? sessions.last?.url ?? environmentURL : nil
    }
}
