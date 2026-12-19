import Foundation

/// A day's food on one plain bar, eaten against the goal at its end, with calories burned so far and
/// by midnight in words below it and one sentence on the gap. Apple's own burn stays on Food's
/// Calories you burn panel. Pure.
struct FuelLine: Equatable {
    let eaten: Double
    let goal: Double?
    /// kcal at the bar's right end: the goal, or what was eaten when that is more.
    let scale: Double
    /// "Eaten 1,422 of 2,700 kcal".
    let eatenText: String
    /// "Burned 1,980 so far · about 2,850 by midnight"; nil without an estimate.
    let burned: String?
    let note: String
    /// The unit the words read in; the values stay kcal.
    let unit: String
    /// "For your cut's 550 a day under today's burn, eat about 2,486 kcal (1,059 more)."; today
    /// only, with a cut or bulk rate and an estimate.
    var plan: String? = nil

    var isOver: Bool { goal.map { eaten > $0 } ?? false }

    /// nil without a goal or an estimate to set the food against.
    static func make(_ food: FoodToday, isToday: Bool = true, units: Units = Units(), locale: Locale = .current) -> FuelLine? {
        let eaten = food.eaten.energy ?? 0
        let goal = isToday ? food.allowance : food.goal?.energy
        guard !food.incompleteEnergy else { return nil }
        guard goal != nil || food.maintenance != nil else { return nil }
        func text(_ kilocalories: Double) -> String { units.energyText(kilocalories, locale: locale) }
        let eatenText = goal.map { "Eaten \(text(eaten)) of \(text($0)) \(units.energyName)" }
            ?? "Eaten \(text(eaten)) \(units.energyName)"
        let burned = food.maintenance.map { burned in
            guard isToday else { return "Burned \(text(burned)) \(units.energyName)" }
            let midnight = food.byMidnight.map { " · about \(text($0)) by midnight" } ?? ""
            return "Burned \(text(burned)) so far\(midnight)"
        }
        let planText = isToday ? food.plannedGap.flatMap { gap in
            (food.byMidnight ?? food.maintenance).map { Self.plan(eaten: eaten, burn: $0, gap: gap, units: units, locale: locale) }
        } : nil
        return FuelLine(eaten: eaten, goal: goal, scale: max(1, goal ?? food.maintenance ?? 0, eaten), eatenText: eatenText, burned: burned,
                        note: note(eaten: eaten, goal: isToday ? food.goal?.energy : nil, estimate: food.maintenance, isToday: isToday,
                                   byMidnight: isToday ? food.byMidnight : nil, units: units),
                        unit: units.energyName, plan: planText)
    }

    /// kcal a day a cut plans under the burn (a bulk, negative: over), from its weekly rate at
    /// 7,700 kcal per kg; nil for maintain or without a rate.
    static func plannedGap(_ phase: GoalPhase) -> Double? {
        guard phase.phase != .maintain, let rate = phase.ratePerWeek, rate != 0 else { return nil }
        return -rate * BodyProgress.kcalPerKilogram / 7
    }

    /// What to eat today for the body goal's rate: the day's burn (by midnight, today) less the
    /// planned gap, and how far what's eaten is from it.
    static func plan(eaten: Double, burn: Double, gap: Double, units: Units = Units(), locale: Locale = .current) -> String {
        func text(_ kilocalories: Double) -> String { units.energyText(kilocalories, locale: locale) }
        let target = max(0, burn - gap)
        let left = (target - eaten).rounded()
        let goal = gap > 0 ? "your cut's \(text(gap)) a day under" : "your bulk's \(text(-gap)) a day over"
        let rest = left >= 0 ? "\(text(left)) more" : "\(text(-left)) past it"
        return "For \(goal) today's burn, eat about \(text(target)) \(units.energyName) (\(rest))."
    }

    /// "Your goal is 182 kcal less than you'll burn by midnight." while the goal still has room, else
    /// what was eaten against the burn. Today reads against the midnight estimate when there is one:
    /// against the burn so far, every morning's goal read as far more than the body uses. Empty
    /// without an estimate.
    static func note(eaten: Double, goal: Double?, estimate: Double?, isToday: Bool = true, byMidnight: Double? = nil,
                     units: Units = Units()) -> String {
        guard let estimate = byMidnight ?? estimate else { return "" }
        let value = max(goal ?? 0, eaten)
        let subject = value > eaten ? "Your goal is" : isToday ? "You've eaten" : "You ate"
        let burned = byMidnight != nil ? "you'll burn by midnight" : isToday ? "you've burned so far" : "you burned"
        let gap = (estimate - value).rounded()
        if gap == 0 { return "\(subject) what \(burned)." }
        return "\(subject) \(units.energyText(abs(gap))) \(units.energyName) \(gap > 0 ? "less" : "more") than \(burned)."
    }
}
