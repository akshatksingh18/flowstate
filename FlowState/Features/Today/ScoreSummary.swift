import Foundation

/// What one score says on Today: the value when ready, or how far its history has filled, or
/// what it needs. Nothing is shown as a score without enough data.
struct ScoreSummary: Equatable {
    enum Kind: String { case recovery = "Recovery", strain = "Strain", sleep = "Sleep" }

    let kind: Kind
    let isReady: Bool
    /// How full the score is, 0–1.
    let fraction: Double
    let text: String
    let unit: String
    let sub: String
    let tone: Tone

    static func waiting(_ kind: Kind, _ reason: Waiting) -> ScoreSummary {
        switch reason {
        case .calibrating(let what, let have, let need):
            ScoreSummary(kind: kind, isReady: false, fraction: need > 0 ? Double(have) / Double(need) : 0,
                         text: have > 0 ? "\(have)/\(need)" : "—", unit: have > 0 ? unit(what) : "",
                         sub: have > 0 ? what : "Needs \(need) \(Waiting.inSentence(what))", tone: .muted)
        case .missing:
            ScoreSummary(kind: kind, isReady: false, fraction: 0, text: "—", unit: "", sub: reason.text, tone: .muted)
        }
    }

    /// The unit for a filling history: "nights", "days" or "min".
    static func unit(_ what: String) -> String {
        let text = what.lowercased()
        if text.contains("night") { return "nights" }
        if text.contains("minute") { return "min" }
        return "days"
    }

    static func recovery(_ outcome: ScoreOutcome<Recovery>) -> ScoreSummary {
        let recovery: Recovery
        switch outcome {
        case .waiting(let reason): return waiting(.recovery, reason)
        case .ready(let value): recovery = value
        }
        return ScoreSummary(kind: .recovery, isReady: true, fraction: recovery.score / 100,
                            text: Format.number(recovery.score), unit: "", sub: bandMark(recovery.band),
                            tone: .band(recovery.band))
    }

    static func strain(_ outcome: ScoreOutcome<Strain>) -> ScoreSummary {
        let strain: Strain
        switch outcome {
        case .waiting(let reason): return waiting(.strain, reason)
        case .ready(let value): strain = value
        }
        // "8.0 from Run": the number first, as in the headline it is a part of.
        let parts = strain.workouts.prefix(2).map { "\(Format.number($0.strain, digits: 1)) from \(Format.activity($0.record.activity))" }
        let sub = parts.isEmpty ? "from \(strain.measuredMinutes) min of heart rate" : parts.joined(separator: ", ")
        return ScoreSummary(kind: .strain, isReady: true, fraction: strain.strain / 21,
                            text: Format.number(strain.strain, digits: 1), unit: "of 21", sub: sub, tone: .strain)
    }

    static func sleep(_ outcome: ScoreOutcome<SleepScore>, asleep: TimeInterval?) -> ScoreSummary {
        let sleep: SleepScore
        switch outcome {
        case .waiting(let reason): return waiting(.sleep, reason)
        case .ready(let value): sleep = value
        }
        let sub = sleep.consistency == nil
            ? "Out of 70 for now"
            : "\(Format.hoursMinutes(asleep ?? 0)) of \(Format.hoursMinutes(sleep.need.need))"
        return ScoreSummary(kind: .sleep, isReady: true, fraction: sleep.score / 100,
                            text: Format.number(sleep.score), unit: "", sub: sub, tone: .sleep)
    }

    static func bandWord(_ band: Recovery.Band) -> String {
        switch band {
        case .green: "High"
        case .yellow: "Medium"
        case .red: "Low"
        }
    }

    /// The band's symbol and word, so it reads without its colour.
    static func bandMark(_ band: Recovery.Band) -> String {
        switch band {
        case .green: "▲ High"
        case .yellow: "● Medium"
        case .red: "▼ Low"
        }
    }

    /// Text without a leading band symbol, which VoiceOver would read out as a shape.
    static func spoken(_ text: String) -> String {
        for mark in ["▲ ", "● ", "▼ "] where text.hasPrefix(mark) { return String(text.dropFirst(mark.count)) }
        return text
    }

    /// What the band means for the day.
    static func bandTitle(_ band: Recovery.Band) -> String {
        switch band {
        case .green: "Well recovered"
        case .yellow: "Partly recovered"
        case .red: "Take it easy"
        }
    }
}
