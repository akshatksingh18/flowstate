import Foundation

/// A day's eating window: from its first to its last food of 50 kcal or more (the line Late meal
/// uses, so black coffee or tea neither opens nor closes it), and the average over the 7 days
/// before. Stated for reading, with no target and no judgement. Pure.
struct EatingWindow: Equatable {
    /// kcal: a food below this is not a meal.
    static let mealMinimum = 50.0
    /// The days before that the average covers.
    static let weekDays = 7
    /// Days with a window, of those 7, that the average needs.
    static let weekMinimum = 3

    let first: Date
    let last: Date

    var seconds: TimeInterval { last.timeIntervalSince(first) }

    /// One day's window and the average of the days before.
    struct Week: Equatable {
        let window: EatingWindow
        /// Seconds; nil with fewer than `weekMinimum` days.
        let average: TimeInterval?
        /// Days before with a window.
        let days: Int
    }

    /// nil without two meals at different times.
    static func day(_ entries: [FoodEntry]) -> EatingWindow? {
        let times = entries.filter { ($0.nutrients.energy ?? 0) >= mealMinimum }.map(\.eatenAt)
        guard let first = times.min(), let last = times.max(), last > first else { return nil }
        return EatingWindow(first: first, last: last)
    }

    /// `day`'s window with the average of the 7 days before; nil when `day` has no window.
    /// `entries` should hold those 8 days.
    static func week(_ entries: [FoodEntry], day: Day, calendar: Calendar = .current) -> Week? {
        let byDay = Dictionary(grouping: entries, by: \.day)
        guard let window = byDay[day].flatMap(Self.day) else { return nil }
        let before = (1...weekDays).compactMap { back in
            byDay[day.adding(days: -back, calendar: calendar)].flatMap(Self.day)?.seconds
        }
        let average = before.count >= weekMinimum ? before.reduce(0, +) / Double(before.count) : nil
        return Week(window: window, average: average, days: before.count)
    }
}
