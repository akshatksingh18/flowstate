import Foundation

/// One score's last 7 days and where it usually sits, for Today's charts. Pure.
struct ScoreWeek: Equatable {
    let kind: ScoreSummary.Kind
    /// The first and last day the chart spans, also where nothing was scored.
    let first: Day
    let last: Day
    /// The days in that span with a score, oldest first; a missing day is left out.
    let values: [DayValue]
    /// As of `last`, from the days before it; nil until there are enough.
    let usual: UsualRange?
    /// The last day is still adding up (today's Strain), so it isn't placed against full days.
    let partial: Bool

    static let length = 7

    /// `value` gives a day's score, or nil when that day has none.
    static func make(_ kind: ScoreSummary.Kind, day: Day, partial: Bool = false, calendar: Calendar = .current,
                     value: (Day) -> Double?) -> ScoreWeek {
        let all = (0...UsualRange.days).reversed().compactMap { offset -> DayValue? in
            let earlier = day.adding(days: -offset, calendar: calendar)
            return value(earlier).map { DayValue(day: earlier, value: $0) }
        }
        let first = day.adding(days: -(length - 1), calendar: calendar)
        return ScoreWeek(kind: kind, first: first, last: day, values: all.filter { $0.day >= first },
                         usual: UsualRange.make(all, before: day, calendar: calendar), partial: partial)
    }

    /// Where the last day sits against the usual range; nil without either, or while it is partial.
    var place: UsualRange.Place? {
        guard !partial, let usual, let latest = values.last, latest.day == last else { return nil }
        return usual.place(latest.value)
    }
}
