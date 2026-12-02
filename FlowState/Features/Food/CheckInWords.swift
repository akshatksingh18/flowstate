import Foundation

/// The weekly goal check-in in words, pure so tests pin them.
struct CheckInWords: Equatable {
    /// The suggested goal, or the goal when on track: "1,970".
    let value: String
    /// "To lose 0.5 kg a week, eat about 1,970 a day."
    let say: String
    /// "Your weight is going down 0.2 kg a week on a goal of 2,300."
    let detail: String
    /// "Use 1,970"; nil when on track, which only has OK.
    let use: String?

    static func make(_ checkIn: GoalCheckIn, mass: MassUnit, units: Units = Units(), locale: Locale = .current) -> CheckInWords {
        let goal = units.energyText(checkIn.goal, locale: locale)
        let aim = aim(checkIn, mass: mass, locale: locale)
        guard let suggested = checkIn.suggested else {
            return CheckInWords(value: goal, say: "On track for your goal.", detail: "Eating about \(goal) a day fits \(aim).", use: nil)
        }
        let value = units.energyText(suggested, locale: locale)
        let say = checkIn.isPartial ? "A step toward \(aim): eat about \(value) a day." : "To \(aim.verb), eat about \(value) a day."
        return CheckInWords(value: value, say: say, detail: trend(checkIn, goal: goal, mass: mass, locale: locale), use: "Use \(value)")
    }

    /// What the body goal asks, as both "losing 0.5 kg a week" and "lose 0.5 kg a week".
    private struct Aim: CustomStringConvertible {
        let description: String
        let verb: String
    }

    private static func aim(_ checkIn: GoalCheckIn, mass: MassUnit, locale: Locale) -> Aim {
        let amount = "\(weight(abs(checkIn.rate), mass, locale: locale)) \(mass.rawValue) a week"
        switch checkIn.phase {
        case .maintain: return Aim(description: "keeping your weight steady", verb: "keep your weight steady")
        case .cut: return Aim(description: "losing \(amount)", verb: "lose \(amount)")
        case .bulk: return Aim(description: "gaining \(amount)", verb: "gain \(amount)")
        }
    }

    private static func trend(_ checkIn: GoalCheckIn, goal: String, mass: MassUnit, locale: Locale) -> String {
        guard let actual = checkIn.actual else { return "Your goal is \(goal) a day now." }
        let shown = mass.value(fromKilograms: abs(actual))
        guard shown >= 0.05 else { return "Your weight is holding steady on a goal of \(goal)." }
        let direction = actual < 0 ? "down" : "up"
        return "Your weight is going \(direction) \(Format.number(shown, digits: 1, locale: locale)) \(mass.rawValue) a week on a goal of \(goal)."
    }

    /// "0.5", or "0.25" when one decimal would round a planned rate.
    static func weight(_ kilograms: Double, _ mass: MassUnit, locale: Locale = .current) -> String {
        let shown = mass.value(fromKilograms: kilograms)
        let digits = abs((shown * 10).rounded() - shown * 10) < 0.001 ? 1 : 2
        return Format.number(shown, digits: digits, locale: locale)
    }

    /// The explanation the card opens, with this check-in's own numbers.
    static func how(_ checkIn: GoalCheckIn, mass: MassUnit, units: Units = Units(), locale: Locale = .current) -> HowItWorks {
        let burned = units.energyText((checkIn.burned / 10).rounded() * 10, locale: locale)
        let gap = units.energyText(abs(checkIn.wanted - checkIn.burned), locale: locale)
        let side = checkIn.wanted < checkIn.burned ? "under" : "over"
        let goalPart = checkIn.phase == .maintain
            ? "Your body goal is to keep your weight steady, so it aims for about what you burn."
            : "Your body goal is \(aim(checkIn, mass: mass, locale: locale)), about \(gap) \(units.energyName) a day \(side) that, at \(units.energyPerKilogram)."
        let step = units.energyText(GoalCheckIn.largestStep, locale: locale), lowest = units.energyText(GoalCheckIn.lowest, locale: locale)
        return HowItWorks(title: "How the check-in works", parts: [
            .init(title: "Calories you burn", text: "Learned from what you logged and how your weight moved over the last \(LearnedMaintenance.windowDays) days: \(burned) \(units.energyName) a day now."),
            .init(title: "What your goal asks", text: goalPart),
            .init(title: "Your food goal", text: "It suggests a step of at most \(step) \(units.energyName) and never under \(lowest). Within \(units.energyText(GoalCheckIn.onTrackMargin, locale: locale)) it says you're on track. Your goal changes only when you tap, and Undo puts it back."),
            .init(title: "When it shows", text: "From the first day of your week until you answer, once your body goal is \(GoalCheckIn.settlingDays) days old."),
        ])
    }
}
