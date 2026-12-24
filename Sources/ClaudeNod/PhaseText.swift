import NodCore
import SwiftUI

extension ServerPhase {
    /// A few words for a folder row. `nil` when the number of sessions says more.
    var label: String? {
        switch self {
        case .stopped: String(localized: "Off", comment: "State of a folder")
        case .starting: String(localized: "Starting…")
        case .running: nil
        case .reconnecting: String(localized: "Reconnecting…")
        case .stopping: String(localized: "Stopping…")
        case .waitingForNetwork: String(localized: "Waiting for network")
        case .pausedOnBattery: String(localized: "Paused on battery")
        case .retrying: String(localized: "Restarting soon")
        case .failed: String(localized: "Needs attention")
        }
    }

    var symbol: String {
        switch self {
        case .running: "circle.fill"
        case .stopped: "circle"
        case .failed: "exclamationmark.circle.fill"
        default: "circle.dotted"
        }
    }

    /// Color is reserved for problems.
    var color: Color {
        if case .failed = self { .orange } else { .primary }
    }
}

enum Format {
    static func duration(
        _ interval: TimeInterval, units: Set<Duration.UnitsFormatStyle.Unit> = [.days, .hours, .minutes]
    ) -> String {
        guard interval >= 60 else { return String(localized: "less than a minute") }
        return Duration.seconds(interval).formatted(
            .units(allowed: units, width: .narrow, maximumUnitCount: 2))
    }

    static func memory(_ bytes: UInt64) -> String {
        bytes.formatted(.byteCount(style: .memory))
    }
}
