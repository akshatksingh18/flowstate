import Foundation

/// The calories a body burns, learned from what was eaten and how the weight moved: the mean
/// logged day, minus the energy the weight trend gained or lost. It is in the food log's own
/// calories, so a log that runs low learns low. It never moves the calorie goal. Rules and
/// sources: scores.md.
struct LearnedMaintenance: Equatable {
    static let windowDays = 28
    static let minimumDays = 21
    static let minimumWeighIns = 8
    /// The share of days that must look whole.
    static let loggedShare = 0.75
    /// The newest weigh-in must be at most this old.
    static let freshDays = 7
    /// Standard errors either side: about four times in five.
    static let errors = 1.28
    /// kcal; the 7,700 kcal per kg is itself a rule of thumb.
    static let minimumMargin = 50.0

    /// kcal a day.
    let daily: Double
    /// kcal either side of it.
    let margin: Double
    /// The days it learned from.
    let days: Int

    /// The change in kg a week that eating `kilocalories` a day leads to.
    func perWeek(eating kilocalories: Double) -> Double {
        (kilocalories - daily) * 7 / BodyProgress.kcalPerKilogram
    }

    /// Learned over the four weeks before `day`; its own food and weight are still coming.
    static func learn(before day: Day, food: [Day: NutrientTotals], readings: [WeightReading],
                      calendar: Calendar = .current) -> LearnedMaintenance? {
        let first = day.adding(days: -windowDays, calendar: calendar), last = day.adding(days: -1, calendar: calendar)
        let weights = BodyProgress.dailyWeights(readings).filter { $0.day >= first && $0.day <= last }
        guard weights.count >= minimumWeighIns, let start = weights.first?.day, let newest = weights.last?.day,
              newest >= day.adding(days: -freshDays, calendar: calendar)
        else { return nil }
        let days = (0..<windowDays).map { first.adding(days: $0, calendar: calendar) }.filter { $0 >= start }
        guard days.count >= minimumDays else { return nil }
        let whole = FoodDays.whole(food.filter { $0.key >= start && $0.key <= last })
        let eaten = whole.values.compactMap(\.total.energy)
        guard Double(eaten.count) >= loggedShare * Double(days.count), let mean = Statistics.mean(eaten) else { return nil }

        let offsets = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($0.element, Double($0.offset)) })
        guard let line = Statistics.line(weights.map { offsets[$0.day] ?? 0 }, weights.map { $0.kilograms }) else { return nil }
        let daily = mean - line.slope * BodyProgress.kcalPerKilogram
        guard daily > 0 else { return nil }

        let weightError = line.error * BodyProgress.kcalPerKilogram
        // Days with no food are guessed from the rest; a full log has nothing to guess.
        let unlogged = 1 - Double(eaten.count) / Double(days.count)
        let foodError = (Statistics.standardDeviation(eaten) ?? 0) * (unlogged / Double(eaten.count)).squareRoot()
        let error = (weightError * weightError + foodError * foodError).squareRoot()
        return LearnedMaintenance(daily: daily, margin: max(minimumMargin, errors * error), days: days.count)
    }
}
