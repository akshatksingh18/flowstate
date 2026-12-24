import Foundation

/// The words for tags and their effects, on the Tags page, Recovery's card and under its score. Pure.
enum TagWords {
    static let footer = "Medians of your tagged nights against your other nights in 90 days. \"Likely\" is where the difference "
        + "falls in 4 of 5 reshuffles of those nights; a range crossing zero reads \"no clear difference\". Late caffeine and "
        + "Late meal count only nights with food logged the evening before. The day after counts once it is over: its Strain, "
        + "and calories on days with food logged. A pattern in your nights, not proof of a cause."
    static let empty = "No tags yet. Tag a night on Today's Last night card in the morning; late caffeine, late meals and "
        + "late workouts tag themselves from what you log."

    static func name(_ metric: TagEffect.Metric) -> String {
        switch metric {
        case .recovery: "Recovery"
        case .hrv: "HRV"
        case .sleepingHeartRate: "Sleeping heart rate"
        case .asleep: "Time asleep"
        case .nextStrain: "Next day's Strain"
        case .nextEaten: "Next day's calories eaten"
        }
    }

    static func unit(_ metric: TagEffect.Metric, units: Units = Units()) -> String {
        switch metric {
        case .recovery, .nextStrain: ""
        case .hrv: "ms"
        case .sleepingHeartRate: "bpm"
        case .asleep: "min"
        case .nextEaten: units.energyName
        }
    }

    /// "−9", "−6 ms", "+18 min", "−1.4", "+240 kcal".
    static func change(_ difference: TagEffect.Difference, units: Units = Units()) -> String {
        withUnit(signed(difference.change, difference.metric, units), difference.metric, units)
    }

    /// "48 against 57 · likely −15 to −3"; time asleep reads as hours: "6h 52m against 7h 10m · likely −35 to −2 min".
    static func sub(_ difference: TagEffect.Difference, units: Units = Units()) -> String {
        let metric = difference.metric
        let medians = metric == .asleep
            ? "\(Format.hoursMinutes(difference.tagged * 60)) against \(Format.hoursMinutes(difference.others * 60))"
            : withUnit("\(number(difference.tagged, metric, units)) against \(number(difference.others, metric, units))", metric, units)
        let range = "\(signed(difference.low, metric, units)) to \(signed(difference.high, metric, units))"
        return "\(medians) · likely \(withUnit(range, metric, units))"
    }

    /// "8 nights against 41 others".
    static func counts(_ effect: TagEffect) -> String {
        "\(effect.tagged) night\(effect.tagged == 1 ? "" : "s") against \(effect.others) other\(effect.others == 1 ? "" : "s")"
    }

    /// Nights so far toward the five a group needs: tagged ones first, then the others.
    static func progress(_ effect: TagEffect) -> (have: Int, title: String, sub: String) {
        let need = TagEffect.minimumNights
        if effect.tagged < need {
            return (effect.tagged, "\(effect.tagged) of \(need) nights", "Shows once \(need) tagged nights have Watch data.")
        }
        return (effect.others, "\(effect.others) of \(need) other nights", "Shows once \(need) nights without it have Watch data.")
    }

    /// Only what is clearly different in the night: "Recovery −9, HRV −6 ms, sleeping heart rate +3 bpm".
    static func summary(_ effect: TagEffect) -> String {
        guard effect.isReady else { return progress(effect).title }
        let clear = effect.differences.filter { $0.isClear && !$0.metric.isNextDay }
        guard !clear.isEmpty else { return "No clear difference yet" }
        return clear.enumerated().map { index, difference in
            let label = name(difference.metric)
            return "\(index == 0 || difference.metric == .hrv ? label : label.lowercased()) \(change(difference))"
        }.joined(separator: ", ")
    }

    /// None of the night's or the day after's measures differs clearly.
    static let unclear = "No clear difference yet in the night or the day after."

    static let cameWithFoot = "These were far more common on its nights than on the others, so part of the difference may be theirs."

    /// "Alcohol came with".
    static func cameWith(_ name: String) -> String { "\(name) came with" }

    /// "6 of 10".
    static func share(_ count: Int, of total: Int) -> String { "\(count) of \(total)" }

    /// "Late meal: 6 of 10 Alcohol nights, 8 of 41 other nights".
    static func companionLabel(_ companion: TagCompanions.Companion, tag: String) -> String {
        "\(TagName.shown(companion.name)): \(companion.withTag) of \(companion.tagNights) \(tag) nights, "
            + "\(companion.withOthers) of \(companion.otherNights) other nights"
    }

    /// "Alcohol without late meal"; "Alcohol, not on a Friday or Saturday".
    static func alone(_ name: String, without: String) -> String {
        without == TagCompanions.weekend ? "\(name), not on a Friday or Saturday" : "\(name) without \(TagName.shown(without).lowercased())"
    }

    /// "4 nights"; "6 nights against 41 others" once it can be compared.
    static func aloneCount(_ alone: TagCompanions.Alone) -> String {
        let nights = "\(alone.nights) night\(alone.nights == 1 ? "" : "s")"
        return alone.isReady ? "\(nights) against \(alone.others) other\(alone.others == 1 ? "" : "s")" : nights
    }

    /// What it waits for, or how it was compared.
    static func aloneSub(_ alone: TagCompanions.Alone, tag: String) -> String {
        let need = TagEffect.minimumNights
        if alone.nights < need {
            let more = need - alone.nights
            return "\(more) more night\(more == 1 ? "" : "s") to compare it on its own"
        }
        if alone.others < need { return "Shows once \(need) nights without \(tag) have Watch data." }
        return "Against the nights without \(tag), by the same medians and likely range."
    }

    /// "Last night: Alcohol · 2, Late meal"; nil without tags.
    static func night(_ tags: [String], drinks: Int?, isToday: Bool) -> String? {
        guard !tags.isEmpty else { return nil }
        let names = tags.map { $0 == TagName.alcohol ? drinks.map { "\(TagName.alcohol) · \($0)" } ?? $0 : TagName.shown($0) }
        return "\(isToday ? "Last night" : "That night"): \(names.joined(separator: ", "))"
    }

    private static func withUnit(_ text: String, _ metric: TagEffect.Metric, _ units: Units = Units()) -> String {
        unit(metric, units: units).isEmpty ? text : "\(text) \(unit(metric, units: units))"
    }

    /// Strain keeps one decimal; calories read in the chosen energy unit.
    private static func number(_ value: Double, _ metric: TagEffect.Metric, _ units: Units) -> String {
        switch metric {
        case .nextStrain: Format.number(value, digits: 1)
        case .nextEaten: units.energyText(value)
        default: Format.number(value)
        }
    }

    private static func signed(_ value: Double, _ metric: TagEffect.Metric, _ units: Units) -> String {
        switch metric {
        case .nextStrain: Format.signed(value, digits: 1)
        case .nextEaten: units.signedEnergy(value)
        default: Format.signed(value)
        }
    }
}
