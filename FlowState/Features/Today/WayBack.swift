import Foundation

/// Today's way back after a break from logging: what has gone quiet, and the usual meal from before
/// the break to log with one tap. It never counts missed days. Pure.
struct WayBack: Equatable {
    /// The last day with food, when no food has been logged for `foodGap` days or more.
    let lastFood: Day?
    /// The last weigh-in's day, when there has been none for `weightGap` days or more.
    let lastWeighIn: Day?
    /// The usual meal from before the break, for the time of day; nil without a habit or a food gap.
    var meal: UsualMeal?

    /// Whole days with no food before the card offers it.
    static let foodGap = 3
    /// Whole days with no weigh-in before the card offers one.
    static let weightGap = 7
    /// The food days logged before, so a new install never sees the card.
    static let foodDaysBefore = 7
    /// How long "Not now" hides it.
    static let quietDays = 7

    /// The way back for `today`, or nil when nothing has gone quiet, nothing was logged before, or it is hidden.
    static func find(foodDays: Set<Day>, weighIns: [Day], hiddenUntil: Day?, today: Day, calendar: Calendar = .current) -> WayBack? {
        if let hiddenUntil, today < hiddenUntil { return nil }
        let earlier = foodDays.filter { $0 < today }
        var lastFood: Day?
        if !foodDays.contains(today), earlier.count >= foodDaysBefore, let last = earlier.max(),
           last < today.adding(days: -foodGap, calendar: calendar) {
            lastFood = last
        }
        var lastWeighIn: Day?
        if let last = weighIns.filter({ $0 <= today }).max(), last < today.adding(days: -weightGap, calendar: calendar) {
            lastWeighIn = last
        }
        guard lastFood != nil || lastWeighIn != nil else { return nil }
        return WayBack(lastFood: lastFood, lastWeighIn: lastWeighIn)
    }

    /// The meals to look for a habit in, the one for the time of day first and then the earlier ones.
    /// Late at night, after dinner, that is dinner.
    static func slots(at now: Date, calendar: Calendar = .current) -> [MealSlot] {
        switch FoodPicker.slot(at: now, calendar: calendar) {
        case .breakfast: [.breakfast]
        case .lunch: [.lunch, .breakfast]
        case .dinner, .snack: [.dinner, .lunch, .breakfast]
        }
    }

    /// "Last food Fri, Nov 27 · weigh-in Mon, Nov 23".
    func when(today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let parts = [
            lastFood.map { "food \(Format.dayTitle($0, today: today, calendar: calendar, locale: locale))" },
            lastWeighIn.map { "weigh-in \(Format.dayTitle($0, today: today, calendar: calendar, locale: locale))" },
        ].compactMap { $0 }
        return "Last " + parts.joined(separator: " · ")
    }
}
