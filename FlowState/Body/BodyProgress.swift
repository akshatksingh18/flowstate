import Foundation

/// The numbers behind Progress, from what was logged only: no day is forward-filled, and a
/// period with no reading is absent, never zero.
enum BodyProgress {
    /// Each day's weight: its first reading. Oldest first.
    static func dailyWeights(_ readings: [WeightReading]) -> [(day: Day, kilograms: Double)] {
        let byDay = Dictionary(grouping: readings, by: \.day)
        return byDay.keys.sorted().compactMap { day in
            byDay[day]?.min { $0.measuredAt < $1.measuredAt }.map { (day: day, kilograms: $0.kilograms) }
        }
    }

    /// The mean of the daily weights in the seven days ending `day`, with how many days had one.
    static func sevenDayMean(_ readings: [WeightReading], endingOn day: Day, calendar: Calendar = .current) -> (kilograms: Double, days: Int)? {
        let first = day.adding(days: -6, calendar: calendar)
        let values = dailyWeights(readings).filter { $0.day >= first && $0.day <= day }.map(\.kilograms)
        guard !values.isEmpty else { return nil }
        return (values.reduce(0, +) / Double(values.count), values.count)
    }

    struct WeekBlock: Equatable {
        let start: Day
        let kilograms: Double
        let days: Int
        /// Against the previous block that had readings.
        let change: Double?
    }

    /// Weekly blocks starting on `weekday` (1 Sunday ... 7 Saturday), so a week's mean lines up
    /// with its tape session. Newest first.
    static func weekBlocks(_ readings: [WeightReading], weekday: Int, calendar: Calendar = .current) -> [WeekBlock] {
        let grouped = Dictionary(grouping: dailyWeights(readings)) { blockStart($0.day, weekday: weekday, calendar: calendar) }
        var previous: Double?
        var blocks: [WeekBlock] = []
        for start in grouped.keys.sorted() {
            let values = grouped[start, default: []].map(\.kilograms)
            let mean = values.reduce(0, +) / Double(values.count)
            blocks.append(WeekBlock(start: start, kilograms: mean, days: values.count, change: previous.map { mean - $0 }))
            previous = mean
        }
        return blocks.reversed()
    }

    static func blockStart(_ day: Day, weekday: Int, calendar: Calendar = .current) -> Day {
        let current = calendar.component(.weekday, from: day.start(calendar: calendar))
        return day.adding(days: -((current - weekday + 7) % 7), calendar: calendar)
    }

    /// A site's change since the latest earlier session that measured it.
    static func change(at site: BodySite, in measurement: BodyMeasurement, history: [BodyMeasurement]) -> Double? {
        guard let now = measurement[site] else { return nil }
        let earlier = history
            .filter { $0.id != measurement.id && $0.recordedAt < measurement.recordedAt && $0[site] != nil }
            .max { $0.recordedAt < $1.recordedAt }
        return earlier?[site].map { now - $0 }
    }

    /// The phase in force on `day`: the latest one started on or before it.
    static func phase(on day: Day, in phases: [GoalPhase]) -> GoalPhase? {
        phases.filter { $0.startDay <= day }.max { $0.startDay < $1.startDay }
    }
}
