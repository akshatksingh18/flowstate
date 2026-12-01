import Foundation

/// A stretch of logged days: each day's totals, and which of them look whole.
enum FoodDays {
    /// A day under this share of the middle day was probably only partly logged.
    static let wholeShare = 0.5

    static func totals(_ entries: [FoodEntry]) -> [Day: NutrientTotals] {
        Dictionary(grouping: entries, by: \.day).mapValues { NutrientTotals($0.map(\.nutrients)) }
    }

    /// The days that look whole: calories known, and not under half of the middle day's.
    static func whole(_ days: [Day: NutrientTotals]) -> [Day: NutrientTotals] {
        guard let middle = Statistics.median(days.values.compactMap(\.total.energy)) else { return [:] }
        return days.filter { ($0.value.total.energy ?? 0) > middle * wholeShare }
    }
}
