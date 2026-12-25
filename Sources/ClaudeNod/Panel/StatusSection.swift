import NodCore
import SwiftUI

struct StatusSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.manager.config.service.isEnabled {
                ServiceRow(config: model.manager.config.service, monitor: model.service)
            }
            Toggle("Keep this Mac awake", isOn: preventsSleep)
                .help("Works while a folder is running. Closing the lid still puts the Mac to sleep.")
        }
        .padding()
    }

    private var preventsSleep: Binding<Bool> {
        model.setting(\.preventsSleep)
    }
}

private struct ServiceRow: View {
    let config: MonitoredServiceConfig
    let monitor: ServiceMonitor

    var body: some View {
        HStack {
            Text(config.name.isEmpty ? String(localized: "Monitored service") : config.name)
            Spacer()
            Text(status)
                .foregroundStyle(isProblem ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            Button("Check Now", systemImage: "arrow.clockwise", action: check)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .disabled(monitor.isChecking || !hasAddress)
                .help("Check Now")
        }
    }

    private var hasAddress: Bool { ServiceChecker.serviceURL(config.url) != nil }
    private var isProblem: Bool { !hasAddress || monitor.status?.isReachable == false }

    private var status: String {
        guard hasAddress else { return String(localized: "No valid address") }
        guard let status = monitor.status else { return String(localized: "Checking…") }
        guard status.isReachable else { return String(localized: "Unreachable") }
        switch status.freshness {
        case .upToDate: return String(localized: "Online · up to date")
        case .updateAvailable(let version): return String(localized: "Online · \(version) available")
        case .unknown: return String(localized: "Online")
        }
    }

    private func check() { Task { await monitor.check() } }
}

extension AppModel {
    /// A binding to one setting, saved on every change.
    func setting<Value>(_ keyPath: WritableKeyPath<AppConfig, Value>) -> Binding<Value> {
        Binding(
            get: { self.manager.config[keyPath: keyPath] },
            set: { value in self.manager.updateConfig { $0[keyPath: keyPath] = value } }
        )
    }
}
