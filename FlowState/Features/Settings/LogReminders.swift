import UserNotifications

/// Reminders that log: the usual meal's notification logs it with "Log it", and the weigh-in's takes
/// the weight typed into it. Set again whenever the app's data changes; off unless turned on in Settings.
@MainActor
enum LogReminders {
    private static let prefix = "flowstate.log."
    private static let mealCategory = "flowstate.meal"
    private static let weightCategory = "flowstate.weight"
    private static let logAction = "log"
    private static let otherAction = "other"
    private static let weighAction = "weigh"

    /// The notifications' buttons; set once at launch, before any answer can arrive.
    static func registerCategories() {
        let log = UNNotificationAction(identifier: logAction, title: "Log it", options: [.authenticationRequired])
        let other = UNNotificationAction(identifier: otherAction, title: "Something else", options: [.foreground])
        let weigh = UNTextInputNotificationAction(identifier: weighAction, title: "Log weight", options: [.authenticationRequired],
                                                  textInputButtonTitle: "Log", textInputPlaceholder: "Weight")
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: mealCategory, actions: [log, other], intentIdentifiers: []),
            UNNotificationCategory(identifier: weightCategory, actions: [weigh], intentIdentifiers: []),
        ])
    }

    /// Asks for notifications when a reminder is turned on; returns a message when it can't remind.
    static func allow(_ data: ScreenData) async -> String? {
        guard !DemoMode.isOn else { return nil }
        if let failure = await RestAlerts.shared.requestPermission() { return failure }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .authorized else {
            return "Notifications are off for FlowState. Turn them on in iOS Settings, Notifications."
        }
        await schedule(data)
        return nil
    }

    /// Replaces the pending reminders with the plan for now.
    static func schedule(_ data: ScreenData, now: Date = .now) async {
        guard !DemoMode.isOn else { return }
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        SentNotifications.cancel(old, center: center)
        let preferences = data.preferences
        guard !preferences.gentle, !preferences.isResting, preferences.remindsMeals || preferences.remindsWeight,
              await center.notificationSettings().authorizationStatus == .authorized else { return }
        var alerts: [LogReminderPlan.Alert] = []
        if preferences.remindsMeals && !preferences.partial(Day(now)) {
            alerts += LogReminderPlan.meals(data.recentEntries(now: now, days: LogReminderPlan.timeDays + 1),
                                            foods: data.myFoods(), now: now)
        }
        if preferences.remindsWeight && !preferences.quiet { alerts += LogReminderPlan.weight(data.weighIns().map(\.measuredAt), now: now) }
        for alert in alerts {
            guard !Task.isCancelled, !data.preferences.gentle else { return }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            let identifier: String
            switch alert.kind {
            case .meal(let slot):
                content.categoryIdentifier = mealCategory
                identifier = "\(prefix)meal.\(slot.rawValue).\(Int(alert.date.timeIntervalSince1970))"
            case .weight:
                content.categoryIdentifier = weightCategory
                identifier = "\(prefix)weight.\(Int(alert.date.timeIntervalSince1970))"
            }
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: alert.date)
            let request = UNNotificationRequest(identifier: identifier, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
            do {
                try await SentNotifications.add(request, center: center)
                if data.preferences.gentle { SentNotifications.cancel([identifier], center: center) }
            } catch {
                data.report("A reminder couldn't be set: \(error.localizedDescription)")
                return
            }
        }
    }

    /// An answer to one of the reminders: logs the usual meal or the typed weight, or opens the app to
    /// log something else.
    static func handle(action: String, identifier: String, text: String?) async {
        guard identifier.hasPrefix(prefix) else { return }
        let data = ScreenData.shared
        guard !data.preferences.gentle else { return }
        let now = Date.now
        let parts = identifier.dropFirst(prefix.count).split(separator: ".")
        if parts.first == "weight" {
            guard action == weighAction else {
                LaunchRequest.shared.asked = .weight
                return
            }
            let unit = data.preferences.massUnit ?? data.weighIns().last?.enteredUnit
                ?? (Locale.current.measurementSystem == .us ? .lb : .kg)
            if let value = text.flatMap(LogReminderPlan.weight(from:)),
               WeightReading.plausibleKilograms.contains(unit.kilograms(value)),
               data.weigh(value, unit, at: now) != nil {
                Haptics.saved()
            } else {
                await tell("That weight wasn't saved", "Open FlowState to log it on Body.")
            }
        } else if parts.first == "meal", parts.count > 1, let slot = MealSlot(rawValue: String(parts[1])) {
            guard !data.preferences.partial(Day(now)) else { return }
            guard action == logAction else {
                LaunchRequest.shared.asked = .meal("")
                return
            }
            guard let meal = data.usualMeal(slot, now: now), data.log(meal, on: Day(now), now: now) != nil else {
                await tell("\(slot.title) wasn't logged", "It may be logged already; open FlowState to check.")
                return
            }
        }
        await schedule(data)
    }

    /// A notification saying an answer couldn't be saved, since the app may not be open to say so.
    private static func tell(_ title: String, _ body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        try? await SentNotifications.add(UNNotificationRequest(identifier: "\(prefix)failed", content: content, trigger: nil))
    }
}
