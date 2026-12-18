import SwiftUI
import UserNotifications

/// Today's evening card: when to be in bed tonight and why, with a one-tap local reminder before it.
struct BedtimeCard: View {
    let bedtime: TodayModel.Bedtime
    let report: (String) -> Void

    @State private var reminded = false

    static let caffeineNote = "In a small lab study, 400 mg of caffeine even 6 hours before bed cut sleep by about an hour."

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 6) {
                Label("Tonight", systemImage: "moon.stars.fill").foregroundStyle(Theme.sleep)
                    .font(Theme.font(15, weight: .semibold))
                Text(bedtime.title).font(Theme.font(24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Button {
                    Task { await toggle() }
                } label: {
                    Label(reminded ? "Reminder set for \(Format.clock(bedtime.plan.reminder))" : "Remind me at \(Format.clock(bedtime.plan.reminder))",
                          systemImage: reminded ? "bell.fill" : "bell")
                        .font(Theme.font(14, weight: .semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Theme.sleep.opacity(0.14)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.sleep)
                .padding(.top, 6)
                .accessibilityHint(reminded ? "Cancels the reminder" : "Sends a notification 30 minutes before")
                DetailSection(bedtime.caffeine == nil ? "Bedtime details" : "Sleep & caffeine", symbol: "bed.double") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(bedtime.sub)
                        Text("Based on your last \(BedtimePlan.nights) nights.")
                        if let caffeine = bedtime.caffeine {
                            Text(caffeine)
                            Text(Self.caffeineNote)
                        }
                    }
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                }
                .padding(.bottom, -10)
            }
        }
        .task(id: bedtime.plan.reminder) { reminded = await BedtimeReminder.isSet(for: bedtime.plan.reminder) }
    }

    private func toggle() async {
        if reminded {
            BedtimeReminder.cancel()
            reminded = false
        } else if let message = await BedtimeReminder.set(bedtime.plan) {
            report(message)
        } else {
            reminded = true
        }
    }
}

/// The one bedtime reminder: a local notification, replaced each time it is set.
@MainActor
enum BedtimeReminder {
    private static let identifier = "flowstate.bedtime"

    /// Returns a message when it can't remind.
    static func set(_ plan: BedtimePlan) async -> String? {
        guard !DemoMode.isOn else { return nil }
        if let failure = await RestAlerts.shared.requestPermission() { return failure }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else {
            return "Notifications are off for FlowState. Turn them on in iOS Settings, Notifications."
        }
        guard plan.reminder.timeIntervalSinceNow >= 1 else { return "It's already past \(Format.clock(plan.reminder))." }
        let content = UNMutableNotificationContent()
        content.title = "Bed by \(Format.clock(plan.inBed))"
        content.body = "For \(Format.shortDuration(plan.need.need)) asleep before \(Format.clock(plan.wake))."
        content.sound = .default
        cancel()
        do {
            try await SentNotifications.add(UNNotificationRequest(identifier: identifier, content: content,
                                                       trigger: UNCalendarNotificationTrigger(dateMatching: when(plan.reminder), repeats: false)))
            return nil
        } catch {
            return "The reminder couldn't be set: \(error.localizedDescription)"
        }
    }

    private static func when(_ date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    static func cancel() {
        SentNotifications.cancel([identifier])
    }

    /// Whether a reminder is pending within a minute of `date`.
    static func isSet(for date: Date) async -> Bool {
        guard !DemoMode.isOn else { return false }
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return pending.contains { request in
            guard request.identifier == identifier, let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let next = trigger.nextTriggerDate() else { return false }
            return abs(next.timeIntervalSince(date)) < 60
        }
    }
}
