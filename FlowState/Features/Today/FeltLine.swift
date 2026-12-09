import Foundation

/// Today's Felt row: the day's latest State of Mind from Apple Health, in its own words. Shown only
/// when one was logged; never part of a score. Pure.
struct FeltLine: Equatable {
    /// "Logged 08:10 in Health · calm, content"
    let sub: String
    /// "Pleasant"
    let value: String

    static func make(_ moods: [MoodLog]?, calendar: Calendar = .current) -> FeltLine? {
        guard let latest = moods?.max(by: { $0.time < $1.time }) else { return nil }
        let logged = "\(latest.kind == .daily ? "Your day, logged" : "Logged") \(Format.clock(latest.time, calendar: calendar)) in Health"
        let words = latest.labels.prefix(3).joined(separator: ", ")
        return FeltLine(sub: words.isEmpty ? logged : "\(logged) · \(words)", value: latest.feeling.words)
    }
}
