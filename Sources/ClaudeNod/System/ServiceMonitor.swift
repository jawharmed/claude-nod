import Foundation
import NodCore
import Observation

/// Checks the optional monitored service every few hours.
@MainActor
@Observable
final class ServiceMonitor {
    private(set) var status: ServiceStatus?
    private(set) var isChecking = false

    @ObservationIgnored private var config = MonitoredServiceConfig()
    @ObservationIgnored private var scheduler: NSBackgroundActivityScheduler?
    @ObservationIgnored private let checker = ServiceChecker()

    func configure(_ newConfig: MonitoredServiceConfig) {
        guard newConfig != config else { return }
        config = newConfig
        status = nil
        scheduler?.invalidate()
        scheduler = nil
        guard config.isEnabled, ServiceChecker.serviceURL(config.url) != nil else { return }

        let scheduler = NSBackgroundActivityScheduler(identifier: "\(AppPaths.bundleIdentifier).service")
        scheduler.repeats = true
        scheduler.interval = Double(config.checkEveryHours) * 3600
        scheduler.schedule { [weak self] completion in
            Task { @MainActor in
                await self?.check()
                completion(.finished)
            }
        }
        self.scheduler = scheduler
        // Wait for typing to end before the first check of a new address.
        let expected = config
        Task {
            try? await Task.sleep(for: .seconds(2))
            if config == expected { await check() }
        }
    }

    func check() async {
        guard config.isEnabled, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        status = await checker.check(config)
    }

    #if DEBUG
        func show(_ demo: ServiceStatus) { status = demo }
    #endif
}
