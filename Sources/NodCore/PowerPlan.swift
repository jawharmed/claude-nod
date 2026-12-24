/// What the power settings ask for right now.
public struct PowerPlan: Equatable, Sendable {
    public let holdsSleepAssertion: Bool
    public let pausesServers: Bool

    public init(policy: BatteryPolicy, preventsSleep: Bool, isOnBattery: Bool, hasRunningServer: Bool) {
        pausesServers = isOnBattery && policy == .stopServers
        let allowedByBattery = !isOnBattery || policy == .unchanged
        holdsSleepAssertion = preventsSleep && hasRunningServer && allowedByBattery
    }
}
