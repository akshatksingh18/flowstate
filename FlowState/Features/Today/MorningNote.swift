import Foundation

/// The morning note: one local notification after the Watch's night reaches the phone, and only
/// when something is off: as many vitals outside your range as Today's note needs, or an hour or
/// more short of the night's need. Silent on ordinary nights. Pure; `MorningNoteAlert` posts it.
struct MorningNote: Equatable {
    /// Short of the need by this much or more counts as off.
    static let shortBy: TimeInterval = 3600
    /// No note from noon: by then it isn't a morning note.
    static let lastHour = 12

    let title: String
    let body: String

    /// The note for the night that ended on `day`; nil on an ordinary night or without a Watch night.
    static func make(_ day: Day, history: ScoreHistory, profile: Profile, target: TimeInterval) -> MorningNote? {
        guard let night = history[day]?.sleep, night.fromWatch else { return nil }
        let vitals = TodayModel.vitalsNote(day, history: history)
        let need = SleepScore.need(day, history: history, profile: profile, target: target).need
        let short = need - night.asleepSeconds >= shortBy
        guard !vitals.isEmpty || short else { return nil }
        var sentences: [String] = []
        if short {
            sentences.append("You slept \(Format.shortDuration(night.asleepSeconds)) of the \(Format.shortDuration(need)) you needed.")
        }
        if !vitals.isEmpty { sentences.append(TodayModel.vitalsWords(vitals)) }
        let title = short && !vitals.isEmpty ? "A short night, and vitals off"
            : short ? "A short night" : "\(vitals.count) vitals outside your range"
        return MorningNote(title: title, body: sentences.joined(separator: " "))
    }

    /// Whether a note may still go out at `now` for `day`: that day, before noon, once.
    static func isDue(_ day: Day, now: Date, lastSent: Day?, calendar: Calendar) -> Bool {
        Day(now, calendar: calendar) == day && calendar.component(.hour, from: now) < lastHour && lastSent != day
    }
}
