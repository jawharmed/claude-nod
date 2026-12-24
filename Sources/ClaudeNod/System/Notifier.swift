import NodCore
import UserNotifications

/// Notifies only when someone has to act.
@MainActor
final class Notifier: NSObject {
    var onOpen: () -> Void = {}

    override init() {
        super.init()
        guard Bundle.main.bundleIdentifier != nil else { return }  // Not running as an app.
        UNUserNotificationCenter.current().delegate = self
    }

    func notify(_ problem: ServerProblem, in folder: FolderConfig) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "\(folder.name) needs your attention")
        content.body = problem.explanation
        // One notification per folder: a newer one replaces the previous one.
        let request = UNNotificationRequest(identifier: folder.id.uuidString, content: content, trigger: nil)
        Task {
            let center = UNUserNotificationCenter.current()
            // The system asks only once, the first time there is something to say.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            try? await center.add(request)
        }
    }
}

extension Notifier: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run { onOpen() }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
