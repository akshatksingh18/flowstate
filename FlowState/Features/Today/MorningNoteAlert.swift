import UserNotifications

/// Posts the morning note when a sync brings the night in: only when it's turned on, before noon,
/// once a day, and only when `MorningNote` finds something off. Local; nothing leaves the phone.
@MainActor
enum MorningNoteAlert {
    private static let identifier = "flowstate.morning"
    private static let sentKey = "flowstate.morningNote.lastSent"

    /// Asks for notifications when the note is turned on; returns a message when it can't send.
    static func allow() async -> String? {
        guard !DemoMode.isOn else { return nil }
        if let failure = await RestAlerts.shared.requestPermission() { return failure }
        guard await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized else {
            return "Notifications are off for FlowState. Turn them on in iOS Settings, Notifications."
        }
        return nil
    }

    /// Called after every sync, in the background too.
    static func check(_ data: ScreenData, history: [DailyInputs], profile: Profile, now: Date = .now) async {
        guard !DemoMode.isOn, data.preferences.sendsMorningNote else { return }
        let calendar = Calendar.current
        let today = Day(now, calendar: calendar)
        let defaults = UserDefaults.standard
        let lastSent = defaults.string(forKey: sentKey).flatMap { Day(key: $0) }
        guard MorningNote.isDue(today, now: now, lastSent: lastSent, calendar: calendar),
              let note = MorningNote.make(today, history: ScoreHistory(history, calendar: calendar), profile: profile,
                                          target: data.preferences.sleepTarget) else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = data.preferences.quiet ? "Morning note" : note.title
        content.body = data.preferences.quiet ? "Your morning note is ready in FlowState." : note.body
        content.sound = .default
        do {
            try await SentNotifications.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil), center: center)
            defaults.set(today.key, forKey: sentKey)
        } catch {
            data.report("The morning note couldn't be sent: \(error.localizedDescription)")
        }
    }
}
