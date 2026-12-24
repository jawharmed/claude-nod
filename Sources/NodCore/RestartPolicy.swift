import Foundation

/// Decides whether to relaunch a server that stopped by itself.
public struct RestartPolicy: Sendable {
    public enum Decision: Equatable, Sendable {
        case retry(after: TimeInterval)
        case giveUp
    }

    public static let delays: [TimeInterval] = [5, 15, 60, 180]
    /// A server that ran this long was healthy: earlier failures no longer count.
    public static let healthyRun: TimeInterval = 10 * 60

    /// Between two tries while Claude can't be reached. These never count as failures.
    public static let offlineDelay: TimeInterval = 2 * 60

    private var consecutiveFailures = 0

    public init() {}

    public mutating func recordFailure(ranFor duration: TimeInterval) -> Decision {
        if duration >= Self.healthyRun { consecutiveFailures = 0 }
        defer { consecutiveFailures += 1 }
        guard consecutiveFailures < Self.delays.count else { return .giveUp }
        return .retry(after: Self.delays[consecutiveFailures])
    }

    public mutating func reset() {
        consecutiveFailures = 0
    }
}
