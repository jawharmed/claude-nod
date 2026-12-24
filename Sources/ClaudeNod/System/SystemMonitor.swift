import AppKit
import IOKit.ps
import Network

/// Listens to the network, sleep and power. Nothing here polls.
@MainActor
final class SystemMonitor {
    var onNetworkChange: (Bool) -> Void = { _ in }
    var onWake: () -> Void = {}
    var onPowerChange: () -> Void = {}

    private let pathMonitor = NWPathMonitor()

    static var isOnBattery: Bool {
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        return source == kIOPSBatteryPowerValue
    }

    func start() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let isOnline = path.status == .satisfied
            Task { @MainActor in self?.onNetworkChange(isOnline) }
        }
        pathMonitor.start(queue: .global(qos: .utility))

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onWake() }
        }
        observePower()
    }

    private func observePower() {
        // The monitor lives as long as the app, so an unretained reference is safe.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let monitor = Unmanaged<SystemMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.onPowerChange() }
        }
        guard let source = IOPSCreateLimitedPowerNotification(callback, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
    }
}
