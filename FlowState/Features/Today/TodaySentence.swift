import Foundation

/// The plain words at the top of Today, from fixed rules: how recovered you are or were, why, and
/// what is next or done. A low score always names its main cause. Pure.
struct TodaySentence: Equatable {
    /// What the words are made from.
    struct Facts {
        var recovery: Recovery?
        /// Why there is no Recovery.
        var waiting: Waiting?
        /// Where the night's HRV sits against your usual.
        var hrv: UsualRange.Place?
        /// Seconds asleep.
        var asleep: TimeInterval?
        var hasWatchData = false
        /// The next lift session's name.
        var next: String?
        /// The day's finished lifts and workouts.
        var done: [String] = []
        var strain: Double?
        /// "640 kcal and 52 g protein left".
        var food: String?
    }

    let title: String
    let detail: String?

    /// From this hour the words look back on the day.
    static let eveningHour = 17
    /// A medium score names a cause that took at least this much off its composite.
    static let causeShare = -0.15

    static func today(_ facts: Facts, hour: Int) -> TodaySentence {
        let body = bodyText(facts, past: false)
        let plan = doneText(facts.done) ?? facts.next.map { "\($0) is next." }
        if hour >= eveningHour {
            var parts: [String] = []
            if !facts.done.isEmpty { parts.append("Good training day.") }
            if let food = facts.food { parts.append("\(food).") }
            if !parts.isEmpty {
                let strain = facts.strain.map { " Strain \(Format.number($0, digits: 1)) so far." } ?? ""
                let looked = doneText(facts.done).map { $0 + strain }
                let isLow = facts.recovery?.band == .red
                return TodaySentence(title: parts.joined(separator: " "), detail: isLow ? body : (looked ?? body))
            }
        }
        if let recovery = facts.recovery {
            let title = "\(ScoreSummary.bandTitle(recovery.band))."
            return TodaySentence(title: recovery.band == .red ? title : join(title, plan), detail: body)
        }
        if let asleep = facts.asleep {
            return TodaySentence(title: join("You slept \(Format.hoursMinutes(asleep)).", plan), detail: body)
        }
        let nothing = facts.hasWatchData ? nil : "Nothing from your Watch yet today."
        return TodaySentence(title: plan ?? nothing ?? "Good to see you.", detail: plan == nil ? body : body ?? nothing)
    }

    static func past(_ facts: Facts) -> TodaySentence {
        guard facts.hasWatchData else {
            return TodaySentence(title: "No Watch data this day.", detail: "Food and lifts you logged still show below.")
        }
        guard let recovery = facts.recovery else {
            return TodaySentence(title: facts.asleep.map { "You slept \(Format.hoursMinutes($0))." } ?? "No night of sleep this day.",
                                 detail: "No Recovery score for this day.")
        }
        let title: String
        switch recovery.band {
        case .green: title = "You were well recovered."
        case .yellow: title = "You were partly recovered."
        case .red: title = "Recovery was low."
        }
        return TodaySentence(title: title, detail: bodyText(facts, past: true))
    }

    // MARK: Parts

    /// The main cause of a lower score, else the night in words, else how far the first score is.
    private static func bodyText(_ facts: Facts, past: Bool) -> String? {
        if let recovery = facts.recovery {
            if recovery.band != .green, let cause = recovery.contributions.first(where: { $0.share < 0 }),
               recovery.band == .red || cause.share <= causeShare {
                return causeText(cause.input, past: past)
            }
            guard let asleep = facts.asleep else { return nil }
            let slept = "You slept \(Format.hoursMinutes(asleep))"
            return facts.hrv.map { "\(slept), and your HRV \(past ? "was" : "is") \(hrvText($0))." } ?? "\(slept)."
        }
        if case .calibrating(_, let have, let need)? = facts.waiting {
            return "Your first Recovery score comes after \(need) nights with your Watch: \(have) so far."
        }
        return nil
    }

    static func causeText(_ input: Recovery.Input, past: Bool) -> String {
        let verb = past ? "was" : "is"
        switch input {
        case .hrv: return "Your HRV \(verb) below your usual, the main reason."
        case .sleepingHeartRate: return "Your sleeping heart rate \(verb) above your usual, the main reason."
        case .sleep: return "You slept less than usual, the main reason."
        case .respiratoryRate: return "Your breathing rate \(verb) above your usual, the main reason."
        case .wristTemperature: return "Your wrist temperature \(verb) above your usual, the main reason."
        }
    }

    private static func hrvText(_ place: UsualRange.Place) -> String {
        switch place {
        case .below: "below your usual range"
        case .inside: "in your usual range"
        case .above: "above your usual range"
        }
    }

    /// "Push day is done.", "Push day and Walking are done.", "3 workouts are done."
    private static func doneText(_ done: [String]) -> String? {
        switch done.count {
        case 0: nil
        case 1: "\(done[0]) is done."
        case 2: "\(done[0]) and \(done[1]) are done."
        default: "\(done.count) workouts are done."
        }
    }

    private static func join(_ first: String, _ second: String?) -> String {
        second.map { "\(first) \($0)" } ?? first
    }
}
