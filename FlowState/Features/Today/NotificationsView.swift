import SwiftUI

/// Every notification sent in the last 90 days, by day, newest first; opened from Today's bell.
struct NotificationsView: View {
    @State private var groups: [NotificationsModel.Group] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if groups.isEmpty {
                    Panel(footer: NotificationsModel.footer) {
                        Text("Nothing sent in the last 90 days.").font(Theme.font(15)).foregroundStyle(Theme.text2)
                    }
                } else {
                    ForEach(groups.indices, id: \.self) { index in
                        let group = groups[index]
                        Panel(group.title, footer: index == groups.count - 1 ? NotificationsModel.footer : nil, flush: true) {
                            ForEach(group.items.indices, id: \.self) { row in
                                if row > 0 { Divider().overlay(Theme.edge) }
                                line(group.items[row])
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .flowPage()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let now = Date.now
            let sent = DemoMode.isOn ? NotificationsModel.demo(now: now) : SentNotifications.standard()?.sent(now: now) ?? []
            groups = NotificationsModel.groups(sent, today: Day(now))
            SentNotifications.markSeen(now: now)
        }
    }

    private func line(_ item: SentNotification) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: NotificationsModel.symbol(item.kind))
                .font(Theme.font(14, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.surfaceHigh))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(Theme.font(15, weight: .semibold))
                if !item.body.isEmpty { Text(item.body).font(Theme.font(13)).foregroundStyle(Theme.text2) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(Format.clock(item.date)).font(Theme.font(12)).foregroundStyle(Theme.text2)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

/// The page's days and words. Pure.
enum NotificationsModel {
    struct Group: Equatable {
        let title: String
        let items: [SentNotification]
    }

    static let footer = "The last 90 days, kept on this iPhone only. Rest-over alerts during a workout aren\u{2019}t kept."

    /// Newest day first, each titled "Today", "Yesterday" or its date.
    static func groups(_ sent: [SentNotification], today: Day, calendar: Calendar = .current, locale: Locale = .current) -> [Group] {
        var order: [Day] = []
        var byDay: [Day: [SentNotification]] = [:]
        for item in sent.sorted(by: { $0.date > $1.date }) {
            let day = Day(item.date, calendar: calendar)
            if byDay[day] == nil { order.append(day) }
            byDay[day, default: []].append(item)
        }
        return order.map { Group(title: Format.dayTitle($0, today: today, calendar: calendar, locale: locale), items: byDay[$0] ?? []) }
    }

    static func symbol(_ kind: SentNotification.Kind) -> String {
        switch kind {
        case .backup: "externaldrive"
        case .install: "app.badge"
        case .bedtime: "bed.double"
        case .meal: "fork.knife"
        case .weight: "scalemass"
        case .morning: "sun.horizon"
        case .other: "bell"
        }
    }

    /// The screenshots' list.
    static func demo(now: Date) -> [SentNotification] {
        [
            SentNotification(id: "flowstate.morning", title: "Last night was short",
                             body: "5 h 40 min asleep, 1 h 30 min under your usual.", date: now.addingTimeInterval(-3 * 3_600)),
            SentNotification(id: "flowstate.log.weight.1", title: "Weigh in?", body: "Log this morning\u{2019}s weight.",
                             date: now.addingTimeInterval(-3.2 * 3_600)),
            SentNotification(id: "flowstate.bedtime", title: "Bed by 23:15", body: "For 7 h 45 min asleep before 07:00.",
                             date: now.addingTimeInterval(-20 * 3_600)),
            SentNotification(id: "flowstate.log.meal.dinner.1", title: "Dinner?", body: "Your usual: chicken, rice and greens.",
                             date: now.addingTimeInterval(-24 * 3_600)),
            SentNotification(id: "flowstate.reminder.backup", title: "Back up FlowState", body: "The last backup was 15 days ago.",
                             date: now.addingTimeInterval(-6 * 86_400)),
        ]
    }
}
