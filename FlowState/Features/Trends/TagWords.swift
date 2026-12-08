import Foundation

/// The words for tags and their effects, on the Tags page, Recovery's card and under its score. Pure.
enum TagWords {
    static let footer = "Medians of your tagged nights against your other nights in 90 days. \"Likely\" is where the difference "
        + "falls in 4 of 5 reshuffles of those nights; a range crossing zero reads \"no clear difference\". Late caffeine and "
        + "Late meal count only nights with food logged the evening before. A pattern in your nights, not proof of a cause."
    static let empty = "No tags yet. Tag a night on Today's Last night card in the morning; late caffeine, late meals and "
        + "late workouts tag themselves from what you log."

    static func name(_ metric: TagEffect.Metric) -> String {
        switch metric {
        case .recovery: "Recovery"
        case .hrv: "HRV"
        case .sleepingHeartRate: "Sleeping heart rate"
        case .asleep: "Time asleep"
        }
    }

    static func unit(_ metric: TagEffect.Metric) -> String {
        switch metric {
        case .recovery: ""
        case .hrv: "ms"
        case .sleepingHeartRate: "bpm"
        case .asleep: "min"
        }
    }

    /// "−9", "−6 ms", "+18 min".
    static func change(_ difference: TagEffect.Difference) -> String {
        withUnit(Format.signed(difference.change), difference.metric)
    }

    /// "48 against 57 · likely −15 to −3"; time asleep reads as hours: "6h 52m against 7h 10m · likely −35 to −2 min".
    static func sub(_ difference: TagEffect.Difference) -> String {
        let metric = difference.metric
        let medians = metric == .asleep
            ? "\(Format.hoursMinutes(difference.tagged * 60)) against \(Format.hoursMinutes(difference.others * 60))"
            : withUnit("\(Format.number(difference.tagged)) against \(Format.number(difference.others))", metric)
        return "\(medians) · likely \(withUnit("\(Format.signed(difference.low)) to \(Format.signed(difference.high))", metric))"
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

    /// Only what is clearly different: "Recovery −9, HRV −6 ms, sleeping heart rate +3 bpm".
    static func summary(_ effect: TagEffect) -> String {
        guard effect.isReady else { return progress(effect).title }
        let clear = effect.differences.filter(\.isClear)
        guard !clear.isEmpty else { return "No clear difference yet" }
        return clear.enumerated().map { index, difference in
            let label = name(difference.metric)
            return "\(index == 0 || difference.metric == .hrv ? label : label.lowercased()) \(change(difference))"
        }.joined(separator: ", ")
    }

    /// "No clear difference yet in Recovery, HRV, sleeping heart rate or time asleep."
    static let unclear = "No clear difference yet in Recovery, HRV, sleeping heart rate or time asleep."

    /// "Last night: Alcohol · 2, Late meal"; nil without tags.
    static func night(_ tags: [String], drinks: Int?, isToday: Bool) -> String? {
        guard !tags.isEmpty else { return nil }
        let names = tags.map { $0 == TagName.alcohol ? drinks.map { "\(TagName.alcohol) · \($0)" } ?? $0 : $0 }
        return "\(isToday ? "Last night" : "That night"): \(names.joined(separator: ", "))"
    }

    private static func withUnit(_ text: String, _ metric: TagEffect.Metric) -> String {
        unit(metric).isEmpty ? text : "\(text) \(unit(metric))"
    }
}
