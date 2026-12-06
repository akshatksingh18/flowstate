import Foundation

/// The Sleep Regularity Index (Phillips 2017): how often you are in the same state, asleep or
/// awake, at the same clock time on consecutive days, from −100 to 100 (100: identical days, 0:
/// no pattern). Each night is the main sleep ending on its day, read minute by minute over the
/// 24 hours from the previous noon; awake stages inside it count as awake, naps as awake. Not
/// part of the Sleep score. Rules: scores.md. Pure.
enum SleepRegularity {
    /// Nights read for one day's index.
    static let nights = 14
    /// Pairs of consecutive nights, both recorded, before an index shows.
    static let minimumPairs = 7
    static let minutesPerDay = 1_440

    /// Each night's minutes asleep, read once, so a run of days shares them.
    struct Nights {
        private let history: ScoreHistory
        private var cache: [Day: [Bool]?] = [:]

        init(_ history: ScoreHistory) {
            self.history = history
        }

        /// The night ending `day`, minute by minute from the previous noon; nil without one.
        mutating func minutes(_ day: Day) -> [Bool]? {
            if let known = cache[day] { return known }
            let calendar = history.calendar
            let read = history[day]?.sleep.map { night in
                SleepRegularity.minutes(night, from: day.start(calendar: calendar).addingTimeInterval(-12 * 3_600))
            }
            cache[day] = read
            return read
        }

        /// The index over the `nights` nights ending `day`; nil with fewer than `minimumPairs` pairs.
        mutating func index(_ day: Day) -> Double? {
            let calendar = history.calendar
            var matches = 0
            var pairs = 0
            for offset in 0..<(nights - 1) {
                let later = day.adding(days: -offset, calendar: calendar)
                guard let second = minutes(later), let first = minutes(later.adding(days: -1, calendar: calendar)) else { continue }
                pairs += 1
                for minute in 0..<minutesPerDay where first[minute] == second[minute] { matches += 1 }
            }
            guard pairs >= minimumPairs else { return nil }
            return 200 * Double(matches) / Double(pairs * minutesPerDay) - 100
        }
    }

    /// The index for one day.
    static func index(_ day: Day, history: ScoreHistory) -> Double? {
        var nights = Nights(history)
        return nights.index(day)
    }

    /// The index for each of the `count` days ending `day`, oldest first, the days without one left out.
    static func recent(_ day: Day, count: Int, history: ScoreHistory) -> [(day: Day, value: Double)] {
        var nights = Nights(history)
        return (0..<count).reversed().compactMap { offset in
            let earlier = day.adding(days: -offset, calendar: history.calendar)
            return nights.index(earlier).map { (earlier, $0) }
        }
    }

    /// The night's asleep minutes over the day from `start`: its asleep stages, or its whole span
    /// when it was stored without them.
    static func minutes(_ night: SleepNight, from start: Date) -> [Bool] {
        var asleep = Array(repeating: false, count: minutesPerDay)
        func mark(_ from: Date, _ to: Date) {
            let first = max(0, Int((from.timeIntervalSince(start) / 60).rounded()))
            let last = min(minutesPerDay, Int((to.timeIntervalSince(start) / 60).rounded()))
            guard first < last else { return }
            for minute in first..<last { asleep[minute] = true }
        }
        if let phases = night.phases, !phases.isEmpty {
            for phase in phases where phase.stage.isAsleep { mark(phase.start, phase.end) }
        } else {
            mark(night.start, night.end)
        }
        return asleep
    }
}
