import Foundation

/// When the reminders that log go off: each usual meal a while after its usual time while it is
/// still unlogged, and the weigh-in a while after its usual time on a day without one, for the rest
/// of today and for tomorrow. Pure.
enum LogReminderPlan {
    struct Alert: Equatable {
        enum Kind: Equatable {
            case meal(MealSlot)
            case weight
        }

        let kind: Kind
        let date: Date
        let title: String
        let body: String
    }

    /// Minutes after the usual time a reminder waits, so it comes only when the thing was forgotten.
    static let grace = 45
    /// Days of history a usual time comes from, and how many of them it needs.
    static let timeDays = 14
    static let timeMinimum = 3
    static let mealSlots: [MealSlot] = [.breakfast, .lunch, .dinner]

    /// The usual meals' reminders; a meal without a usual meal (`UsualMeal`) or a usual time gets none.
    static func meals(_ entries: [FoodEntry], foods: [Food], now: Date, calendar: Calendar = .current) -> [Alert] {
        let today = Day(now, calendar: calendar)
        let first = today.adding(days: -timeDays, calendar: calendar)
        return mealSlots.flatMap { slot -> [Alert] in
            let eaten = entries.filter { $0.slot == slot && $0.day >= first && $0.day < today }.map(\.eatenAt)
            guard let minute = usualMinute(eaten, calendar: calendar) else { return [] }
            return (0...1).compactMap { offset -> Alert? in
                let day = today.adding(days: offset, calendar: calendar)
                let date = day.start(calendar: calendar).addingTimeInterval(Double(minute + grace) * 60)
                guard date > now, !entries.contains(where: { $0.day == day && $0.slot == slot }),
                      let meal = UsualMeal.make(entries, foods: foods, slot: slot, today: day, calendar: calendar) else { return nil }
                return Alert(kind: .meal(slot), date: date, title: "\(meal.title)?", body: meal.names)
            }
        }
    }

    /// The weigh-in's reminders, from the times of the recent weigh-ins.
    static func weight(_ weighIns: [Date], now: Date, calendar: Calendar = .current) -> [Alert] {
        let today = Day(now, calendar: calendar)
        let first = today.adding(days: -timeDays, calendar: calendar)
        let recent = weighIns.filter { Day($0, calendar: calendar) >= first && Day($0, calendar: calendar) < today }
        guard let minute = usualMinute(recent, calendar: calendar) else { return [] }
        let days = Set(weighIns.map { Day($0, calendar: calendar) })
        return (0...1).compactMap { offset -> Alert? in
            let day = today.adding(days: offset, calendar: calendar)
            let date = day.start(calendar: calendar).addingTimeInterval(Double(minute + grace) * 60)
            guard date > now, !days.contains(day) else { return nil }
            return Alert(kind: .weight, date: date, title: "Morning weigh-in", body: "Type your weight here to log it.")
        }
    }

    /// The middle minute of the day of each day's first time; nil with fewer than `timeMinimum` days.
    static func usualMinute(_ dates: [Date], calendar: Calendar = .current) -> Int? {
        var firsts: [Day: Int] = [:]
        for date in dates {
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            let day = Day(date, calendar: calendar)
            firsts[day] = min(firsts[day] ?? minute, minute)
        }
        guard firsts.count >= timeMinimum else { return nil }
        let sorted = firsts.values.sorted()
        return sorted[(sorted.count - 1) / 2]
    }

    /// The number typed into the weigh-in's reply ("78,4 kg" reads 78.4); nil without one.
    static func weight(from text: String) -> Double? {
        guard let range = text.range(of: #"[0-9]+([.,][0-9]+)?"#, options: .regularExpression) else { return nil }
        return Double(text[range].replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
    }
}
