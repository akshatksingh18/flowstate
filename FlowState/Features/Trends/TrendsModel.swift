import Foundation

/// Every metric over the last three months, computed without SwiftUI; a range picks the days
/// shown. Missing days are left out, never zero. Totals that build through the day (Strain,
/// steps, calories) end yesterday, so a half-finished day never pulls the average down.
struct TrendsModel: Equatable {
    enum Metric: String, CaseIterable {
        case recovery = "Recovery"
        case hrv = "HRV"
        case sleepingHeartRate = "Sleeping HR"
        case sleep = "Sleep"
        case strain = "Strain"
        case steps = "Steps"
        case weight = "Weight"
        case calories = "Calories"

        /// Whether the day's value builds until midnight, so today isn't finished.
        var isDailyTotal: Bool { self == .strain || self == .steps || self == .calories }
    }

    /// The colour family a metric is drawn in.
    enum Family: Equatable {
        case recovery, strain, sleep, accent
    }

    enum Range: Int, CaseIterable {
        case week = 7, month = 30, quarter = 90

        var label: String {
            switch self {
            case .week: "7 days"
            case .month: "30 days"
            case .quarter: "3 months"
            }
        }
    }

    struct Summary: Equatable {
        let metric: Metric
        /// Oldest first, in the shown unit (hours for sleep).
        let values: [DayValue]
        let average: String?
        let low: String?
        let high: String?
        let latest: String?
        /// "Nov 28" when the latest value isn't today's.
        let latestDay: String?
    }

    static let days = 90

    let today: Day
    /// The unit each metric reads in, after its number ("" when it has none).
    let units: [Metric: String]
    /// Every metric's values over `days`, oldest first.
    let series: [Metric: [DayValue]]

    static func make(history inputs: [DailyInputs], readings: [WeightReading], eaten: [Day: Double], profile: Profile,
                     today: Day, unit preferred: MassUnit? = nil, units shown: Units = Units(), calendar: Calendar = .current) -> TrendsModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let unit = BodyProgress.displayUnit(readings, preferred: preferred)
        let first = today.adding(days: -(days - 1), calendar: calendar)
        let span = (0..<days).map { first.adding(days: $0, calendar: calendar) }

        func values(_ metric: Metric, _ value: (Day) -> Double?) -> [DayValue] {
            span.filter { !metric.isDailyTotal || $0 < today }.compactMap { day in value(day).map { DayValue(day: day, value: $0) } }
        }

        var series: [Metric: [DayValue]] = [:]
        series[.recovery] = values(.recovery) { Recovery.compute($0, history: history).value?.score }
        series[.hrv] = values(.hrv) { history[$0].flatMap(Recovery.Input.hrv.value).map { exp($0) } }
        series[.sleepingHeartRate] = values(.sleepingHeartRate) { history[$0]?.sleepingHeartRate }
        series[.sleep] = values(.sleep) { history[$0]?.sleep.map { $0.asleepSeconds / 3600 } }
        series[.strain] = values(.strain) { Strain.compute($0, history: history, profile: profile).value?.strain }
        series[.steps] = values(.steps) { history[$0]?.steps }
        let means = Dictionary(BodyProgress.meanLine(readings, from: first, calendar: calendar).map { ($0.day, $0.kilograms) },
                               uniquingKeysWith: { _, last in last })
        series[.weight] = values(.weight) { means[$0].map { unit.value(fromKilograms: $0) } }
        series[.calories] = values(.calories) { eaten[$0].map(shown.energy.value(fromKilocalories:)) }

        let units: [Metric: String] = [.recovery: "", .hrv: "ms", .sleepingHeartRate: "bpm", .sleep: "", .strain: "", .steps: "",
                                       .weight: unit.rawValue, .calories: shown.energyName]
        return TrendsModel(today: today, units: units, series: series)
    }

    /// One metric over the range: its values and the average, low, high and latest.
    func summary(_ metric: Metric, _ range: Range, calendar: Calendar = .current, locale: Locale = .current) -> Summary {
        let first = today.adding(days: -(range.rawValue - 1), calendar: calendar)
        let shown = (series[metric] ?? []).filter { $0.day >= first }
        let numbers = shown.map(\.value)
        let text = { (value: Double) in Self.text(metric, value, locale: locale) }
        let latest = shown.last
        return Summary(metric: metric, values: shown,
                       average: Statistics.mean(numbers).map(text),
                       low: numbers.min().map(text), high: numbers.max().map(text),
                       latest: latest.map { text($0.value) },
                       latestDay: latest.flatMap { $0.day == today ? nil : Format.shortDate($0.day, calendar: calendar, locale: locale) })
    }

    /// The chart's value range: the values with 15% headroom each side (at least 0.5), never
    /// below zero for values that never are, so the area fill reaches the chart's floor.
    static func domain(_ values: [Double]) -> ClosedRange<Double> {
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let pad = max((high - low) * 0.15, 0.5)
        let floor = low >= 0 ? max(0, low - pad) : low - pad
        return floor...(high + pad)
    }

    // MARK: Wording

    static func family(_ metric: Metric) -> Family {
        switch metric {
        case .recovery, .hrv, .sleepingHeartRate: .recovery
        case .sleep: .sleep
        case .strain: .strain
        case .steps, .weight, .calories: .accent
        }
    }

    /// A value as the metric reads: "61", "7h 43m", "11.6", "8,412", "78.3".
    static func text(_ metric: Metric, _ value: Double, locale: Locale = .current) -> String {
        switch metric {
        case .sleep: Format.hoursMinutes(value * 3600)
        case .strain, .weight: Format.number(value, digits: 1, locale: locale)
        default: Format.number(value, locale: locale)
        }
    }

    static let footer = "Days with no data are left out, not counted as zero. Strain, steps and calories end yesterday, the last full day."

    /// What shows when the range has no value: a longer range that has one, or how to get the first.
    func empty(_ metric: Metric, _ range: Range) -> String {
        guard series[metric, default: []].isEmpty else {
            return "Nothing in the last \(range.label). Try \(Range.quarter.label)."
        }
        return switch metric {
        case .recovery: "Wear your Watch to bed: your first Recovery score comes after \(Recovery.minimumNights) nights."
        case .hrv, .sleepingHeartRate, .sleep: "Wear your Watch to bed and it shows up here."
        case .strain: "Wear your Watch day and night and it shows up here."
        case .steps: "Wear your Watch or carry your phone and your steps show up here tomorrow."
        case .weight: "Log your weight on Body and it shows up here."
        case .calories: "Log what you eat on Food and it shows up here tomorrow."
        }
    }
}
