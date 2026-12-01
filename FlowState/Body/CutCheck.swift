import Foundation

/// The one thing worth saying about a cut: losing faster than held muscle in a study, else too
/// little protein, else too little fibre. nil when the cut is fine, outside a cut, and until there
/// are enough days. It never changes a goal. Rules and sources: scores.md.
enum CutCheck: Equatable {
    /// Percent of body weight a week.
    case tooFast(percent: Double)
    /// Grams a day, and the grams the weight asks for.
    case lowProtein(grams: Double, wanted: Double)
    case lowFibre(grams: Double)

    static let weeklyPercent = 0.7
    static let proteinPerKilogram = 1.6
    static let fibre = 25.0
    /// Logged days an average needs.
    static let loggedDays = 14
    /// A cut this young still shows the weight from before it, and the water it loses first.
    static let settlingDays = 14

    static func find(phase: GoalPhase?, trend: BodyProgress.Trend?, kilograms: Double?, food: [Day: NutrientTotals],
                     today: Day, calendar: Calendar = .current) -> CutCheck? {
        guard let phase, phase.phase == .cut, phase.endDay.map({ today <= $0 }) ?? true, let kilograms,
              phase.startDay.adding(days: settlingDays, calendar: calendar) <= today
        else { return nil }
        if let trend {
            // As shown, so a rate never reads "0.7%" beside "faster than 0.7%".
            let percent = (-trend.perWeek / kilograms * 1_000).rounded() / 10
            if percent > weeklyPercent { return .tooFast(percent: percent) }
        }
        let wanted = proteinPerKilogram * kilograms
        if let protein = average(.protein, food), protein.rounded() < wanted.rounded(.down) {
            return .lowProtein(grams: protein, wanted: wanted)
        }
        if let grams = average(.fiber, food), grams.rounded() < fibre { return .lowFibre(grams: grams) }
        return nil
    }

    /// The mean of the newest `loggedDays` whole days whose every entry had a value.
    static func average(_ nutrient: Nutrient, _ food: [Day: NutrientTotals]) -> Double? {
        let days = FoodDays.whole(food).filter { $0.value.isComplete(nutrient) }
        let newest = days.keys.sorted().suffix(loggedDays)
        guard newest.count == loggedDays else { return nil }
        return Statistics.mean(newest.compactMap { days[$0]?.total[nutrient] })
    }
}
