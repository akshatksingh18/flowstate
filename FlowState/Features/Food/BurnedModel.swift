import Foundation

/// Food's "Calories you burn": the day so far (or whole), where it ends, its parts as a bar and
/// rows, and Apple's number beside. Pure.
struct BurnedModel: Equatable {
    struct Part: Equatable {
        let label: String
        let sub: String
        let kilocalories: Double
        let value: String
        let tone: Tone
    }

    let total: String
    /// "so far today" or "that day".
    let caption: String
    /// "From 80.0 kg (7-day average), 178 cm, age 30: resting rate 1,768 a day".
    let basis: String
    /// "About 2,950 by midnight if the evening stays quiet"; today only.
    let byMidnight: String?
    let parts: [Part]
    /// Apple's active plus resting energy; nil unless both are known.
    let apple: String?
    /// Why the day isn't matched to the weight yet; nil once it is.
    let unmatched: String?

    static func make(_ energy: Energy, kilograms: Double?, profile: Profile, day: Day, eaten: NutrientTotals, isToday: Bool,
                     units: Units = Units(), locale: Locale = .current) -> BurnedModel {
        func kcal(_ value: Double) -> String { units.energyText(value, locale: locale) }
        func time(_ minutes: Double) -> String { Format.duration(minutes * 60) }

        var basis = [kilograms.map { "\(Format.number($0, digits: 1, locale: locale)) kg (7-day average)" }]
        basis.append(profile.heightCentimeters.map { "\(Format.number($0, locale: locale)) cm" })
        basis.append(profile.age(on: day).map { "age \($0)" })

        var parts = [
            Part(label: "Asleep", sub: time(energy.asleepMinutes) + (energy.sleepAssumed ? ", from your sleep target (no Watch sleep)" : ", at your resting rate"),
                 kilocalories: energy.asleep, value: kcal(energy.asleep), tone: .sleep),
            Part(label: "Awake", sub: "\(time(energy.awakeMinutes)), \(Format.number(Energy.awakeFactor, digits: 1, locale: locale)) × your resting rate",
                 kilocalories: energy.awake, value: kcal(energy.awake), tone: .muted),
            Part(label: "Walking", sub: energy.walkingKilometres.map {
                "\(units.distanceText($0 * 1_000, digits: 1, locale: locale)) \(units.distanceName) outside runs and the treadmill"
            } ?? "No distance in Health", kilocalories: energy.walking, value: kcal(energy.walking), tone: .strain),
        ]
        for session in energy.sessions {
            parts.append(part(session, units: units, locale: locale))
        }
        let protein = eaten.total.protein.map { ", \(Format.number($0, locale: locale)) g protein" } ?? ""
        parts.append(Part(label: "Digestion", sub: eaten.entryCount == 0 ? "No food logged" : "\(kcal(eaten.total.energy ?? 0)) \(units.energyName) eaten\(protein)",
                          kilocalories: energy.digestion, value: kcal(energy.digestion), tone: .food))
        if let offset = energy.offset, let match = energy.match {
            parts.append(Part(label: "Matched to your weight", sub: "\(units.signedEnergy(offset, locale: locale)) a day, from 4 weeks of food and weight",
                              kilocalories: match, value: (match < 0 ? Format.minus : "") + kcal(abs(match)), tone: .heart))
        }
        return BurnedModel(
            total: kcal(energy.total),
            caption: isToday ? "so far today" : "that day",
            basis: "From " + basis.compactMap { $0 }.joined(separator: ", ") + ": resting rate \(kcal(energy.person.bmr)) a day",
            byMidnight: isToday ? energy.byMidnight.map { "About \(kcal($0)) by midnight if the evening stays quiet" } : nil,
            parts: parts,
            apple: energy.appleEnergy.map(kcal),
            unmatched: energy.offset == nil
                ? "Not matched to your weight yet: that takes 3 of the last 4 weeks of food logged and 8 weigh-ins." : nil
        )
    }

    private static func part(_ session: Energy.Session, units: Units, locale: Locale) -> Part {
        let minutes = Format.duration(session.interval.duration)
        func kcal(_ value: Double) -> String { units.energyText(value, locale: locale) }
        switch session.kind {
        case .treadmill:
            return Part(label: session.title ?? "Treadmill", sub: "\(minutes), from its speed and incline",
                        kilocalories: session.kilocalories, value: kcal(session.kilocalories), tone: .recovery)
        case .lift:
            let range = session.low.flatMap { low in session.high.map { "\(kcal(low))–\(kcal($0))" } }
            return Part(label: session.title ?? "Lift session", sub: [minutes, range.map { "likely \($0)" }].compactMap { $0 }.joined(separator: " · "),
                        kilocalories: session.kilocalories, value: kcal(session.kilocalories), tone: .band(.yellow))
        case .run:
            let distance = session.metres > 0 ? " · \(units.distanceText(session.metres, digits: 1, locale: locale)) \(units.distanceName), with its climb" : ""
            return Part(label: "Run", sub: minutes + distance, kilocalories: session.kilocalories, value: kcal(session.kilocalories), tone: .strain)
        case .workout(let activity):
            return Part(label: Format.activity(activity), sub: "\(minutes) · Apple's active calories plus your resting rate",
                        kilocalories: session.kilocalories, value: kcal(session.kilocalories), tone: .strain)
        }
    }
}
