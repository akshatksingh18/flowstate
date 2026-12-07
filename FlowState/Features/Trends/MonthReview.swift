import Foundation

/// A finished month added up for Trends: its best night, hardest day, Recovery, running, lifting and
/// weight change, each line only when the month has its data. Pure.
struct MonthReview: Equatable {
    struct Line: Equatable {
        let label: String
        let sub: String
        let value: String
        let unit: String
    }

    /// Days at each end of the month whose weigh-ins are averaged for the change.
    static let weightDays = 7

    let title: String
    /// "30 days, 29 nights with your Watch".
    let sub: String
    let lines: [Line]

    static func make(
        containing day: Day, history inputs: [DailyInputs], lifts: [LiftWorkout], weights: [WeightReading], profile: Profile,
        sleepTarget: TimeInterval, units: Units, massUnit: MassUnit, calendar: Calendar = .current, locale: Locale = .current
    ) -> MonthReview {
        let grid = MonthGrid.make(containing: day, weekday: 2, calendar: calendar, locale: locale)
        let days = grid.weeks.joined().compactMap { $0 }
        let inMonth = { (other: Day) in other >= grid.first && other <= grid.last }
        let history = ScoreHistory(inputs, calendar: calendar)
        let date = { (day: Day) in Format.shortDate(day, calendar: calendar, locale: locale) }
        var lines: [Line] = []

        let sleeps = days.compactMap { day in
            SleepScore.compute(day, history: history, profile: profile, target: sleepTarget).value.map { (day, $0.score) }
        }
        if let best = sleeps.max(by: { $0.1 < $1.1 }) {
            let asleep = history[best.0]?.sleep.map { " · \(Format.hoursMinutes($0.asleepSeconds)) asleep" } ?? ""
            lines.append(Line(label: "Best night", sub: date(best.0) + asleep, value: Format.number(best.1, locale: locale), unit: "sleep"))
        }

        let strains = days.compactMap { day in Strain.compute(day, history: history, profile: profile).value.map { (day, $0.strain) } }
        if let hardest = strains.max(by: { $0.1 < $1.1 }) {
            let names = (history[hardest.0]?.workouts ?? []).map { Format.activity($0.activity).lowercased() }
            let what = names.isEmpty ? "" : " · " + Array(Set(names)).sorted().joined(separator: " and ")
            lines.append(Line(label: "Hardest day", sub: date(hardest.0) + what, value: Format.number(hardest.1, digits: 1, locale: locale), unit: "strain"))
        }

        let recoveries = days.compactMap { Recovery.compute($0, history: history).value }
        if let average = Statistics.mean(recoveries.map(\.score)) {
            let counts = [Recovery.Band.green, .yellow, .red].map { band in (band, recoveries.filter { $0.band == band }.count) }
            let sub = counts.filter { $0.1 > 0 }.map { "\($0.1) \(ScoreSummary.bandWord($0.0).lowercased())" }.joined(separator: ", ")
            lines.append(Line(label: "Recovery", sub: sub, value: Format.number(average, locale: locale), unit: "average"))
        }

        let runs = days.flatMap { history[$0]?.workouts ?? [] }.filter { $0.activity == WorkoutRecord.running && ($0.distance ?? 0) > 0 }
        if let longest = runs.compactMap(\.distance).max() {
            let total = runs.compactMap(\.distance).reduce(0, +)
            lines.append(Line(label: "Running", sub: "\(count(runs.count, "run", "runs")) · longest \(units.distanceText(longest, digits: 1, locale: locale)) \(units.distanceName)",
                              value: units.distanceText(total, digits: 1, locale: locale), unit: units.distanceName))
        }

        let sessions = lifts.filter { !$0.isActive && inMonth(Day($0.startedAt, calendar: calendar)) }
        if !sessions.isEmpty {
            let records = sessions.reduce(0) { $0 + LiftProgress.records(in: $1, earlier: lifts).count }
            let sets = sessions.reduce(0) { $0 + $1.setCount }
            let recordWords = records == 0 ? "" : " · \(count(records, "record", "records"))"
            lines.append(Line(label: "Lifting", sub: count(sessions.count, "session", "sessions") + recordWords,
                              value: Format.number(Double(sets), locale: locale), unit: "sets"))
        }

        if let change = weightChange(weights, first: grid.first, last: grid.last, calendar: calendar) {
            let value = massUnit.value(fromKilograms: change)
            let shown = Format.number(abs(value), digits: 1, locale: locale)
            lines.append(Line(label: "Weight", sub: "First \(weightDays) days' average to the last \(weightDays) days'",
                              value: (shown == Format.number(0, digits: 1, locale: locale) ? "" : value < 0 ? Format.minus : "+") + shown,
                              unit: massUnit.rawValue))
        }

        let nights = days.filter { history[$0]?.sleep?.fromWatch == true }.count
        return MonthReview(title: grid.title, sub: "\(count(days.count, "day", "days")), \(count(nights, "night", "nights")) with your Watch",
                           lines: lines)
    }

    /// kg from the mean of the month's first days' weigh-ins to the mean of its last days'; nil
    /// without a weigh-in at each end.
    static func weightChange(_ weights: [WeightReading], first: Day, last: Day, calendar: Calendar) -> Double? {
        let early = weights.filter { $0.day >= first && $0.day < first.adding(days: weightDays, calendar: calendar) }.map(\.kilograms)
        let late = weights.filter { $0.day <= last && $0.day > last.adding(days: -weightDays, calendar: calendar) }.map(\.kilograms)
        guard let start = Statistics.mean(early), let end = Statistics.mean(late) else { return nil }
        return end - start
    }

    private static func count(_ value: Int, _ one: String, _ many: String) -> String {
        "\(value) \(value == 1 ? one : many)"
    }
}
