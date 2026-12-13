import UserNotifications

/// The end-of-rest alert: one local notification with sound (and the vibration iOS pairs with
/// it), shown even while FlowState is open, and the lock screen's countdown (`RestActivity`).
/// Permission is asked when the first session starts.
@MainActor
final class RestAlerts: NSObject, UNUserNotificationCenterDelegate {
    static let shared = RestAlerts()
    private static let identifier = "flowstate.rest"
    /// App storage keys for the running rest: when it ends (seconds since 1970, 0 for none) and
    /// how long it was set for, so the header ring survives the app being closed.
    nonisolated static let endsKey = "liftRestEnds"
    nonisolated static let lengthKey = "liftRestLength"

    private var center: UNUserNotificationCenter { .current() }

    func install() {
        center.delegate = self
    }

    /// Asks once; returns a message when the request itself failed.
    func requestPermission() async -> String? {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return nil }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
            return nil
        } catch {
            return "Rest alerts couldn't be set up: \(error.localizedDescription)"
        }
    }

    /// Replaces any pending alert with one at `date`; a failure to set it goes to `onError`.
    func schedule(at date: Date, next exercise: String, onError: @escaping (String) -> Void) {
        removeAlert()
        let interval = date.timeIntervalSinceNow
        guard interval >= 1 else {
            Task { await RestActivity.shared.end() }
            return
        }
        Task {
            if let message = await RestActivity.shared.show(ends: date, next: exercise) { onError(message) }
        }
        let content = UNMutableNotificationContent()
        content.title = "Rest over"
        content.body = "Next set: \(exercise)"
        content.sound = .default
        let request = UNNotificationRequest(identifier: Self.identifier, content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false))
        let center = center
        Task {
            do {
                try await center.add(request)
            } catch {
                onError("The rest alert couldn't be set: \(error.localizedDescription)")
            }
        }
    }

    func cancel() {
        removeAlert()
        Task { await RestActivity.shared.end() }
    }

    private func removeAlert() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// An answer to a reminder that logs goes to `LogReminders`.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let identifier = response.notification.request.identifier
        let text = (response as? UNTextInputNotificationResponse)?.userText
        await LogReminders.handle(action: action, identifier: identifier, text: text)
    }
}
