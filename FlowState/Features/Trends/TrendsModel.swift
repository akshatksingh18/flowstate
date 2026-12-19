import Foundation

/// Every metric over the last `days`, computed without SwiftUI; a range picks the days shown.
/// Missing days are left out, never zero. Totals that build through the day (Strain, steps, food)
/// end yesterday, so a half-finished day never pulls the average down.
struct TrendsModel: Equatable {
    enum Metric: String, CaseIterable {
        case recovery = "Recovery"
        case hrv = "HRV"
        case sleepingHeartRate = "Sleeping heart rate"
        case breathing = "Breathing rate"
        case sleep = "Time asleep"
        case sleepScore = "Sleep score"
        case steps = "Steps"
        case strain = "Strain"
        case calories = "Calories eaten"
        case protein = "Protein"
        case weight = "Weight"

        /// Whether the day's value builds until midnight, so today isn't finished.
        var isDailyTotal: Bool { self == .strain || self == .steps || self == .calories || self == .protein }

        /// Weight moves on purpose, so it has no usual range.
        var hasUsual: Bool { self != .weight }
    }

    /// What the page picks from first.
    enum Group: String, CaseIterable {
        case heart = "Heart"
        case sleep = "Sleep"
        case activity = "Activity"
        case food = "Food"
        case body = "Body"

        /// The first is the one a tap on the group shows.
        var metrics: [Metric] {
            switch self {
            case .heart: [.hrv, .recovery, .sleepingHeartRate, .breathing]
            case .sleep: [.sleep, .sleepScore]
            case .activity: [.steps, .strain]
            case .food: [.calories, .protein]
            case .body: [.weight]
            }
        }
    }

    enum Range: Int, CaseIterable {
        case week = 7, month = 30, quarter = 90, year = 365

        var label: String {
            switch self {
            case .week: "7 days"
            case .month: "30 days"
            case .quarter: "3 months"
            case .year: "1 year"
            }
        }

        /// How many days of values the model must hold to show it.
        var modelDays: Int { max(rawValue, Range.quarter.rawValue) }
    }

    struct Summary: Equatable {
        let metric: Metric
        /// Oldest first, in the shown unit (hours for sleep).
        let values: [DayValue]
        let average: String?
        let low: String?
        let high: String?
        let usual: UsualRange?
        /// Values outside your usual range; nil without one.
        let outside: Int?
    }

    let today: Day
    /// How many days the series cover.
    var days = Range.quarter.rawValue
    /// The unit each metric reads in, after its number ("" when it has none).
    let units: [Metric: String]
    /// Every metric's values over `days`, oldest first.
    let series: [Metric: [DayValue]]
    /// Each metric's usual range as of today.
    var usual: [Metric: UsualRange] = [:]

    static func make(
        history inputs: [DailyInputs], readings: [WeightReading], eaten: [Day: Nutrients], profile: Profile, today: Day,
        days: Int = Range.quarter.rawValue, sleepTarget: TimeInterval = SleepScore.defaultTarget, unit preferred: MassUnit? = nil,
        units shown: Units = Units(), calendar: Calendar = .current
    ) -> TrendsModel {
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
        series[.breathing] = values(.breathing) { history[$0]?.respiratoryRate }
        series[.sleep] = values(.sleep) { history[$0]?.sleep.map { $0.asleepSeconds / 3600 } }
        series[.sleepScore] = values(.sleepScore) {
            SleepScore.compute($0, history: history, profile: profile, target: sleepTarget).value?.score
        }
        series[.strain] = values(.strain) { Strain.compute($0, history: history, profile: profile).value?.strain }
        series[.steps] = values(.steps) { history[$0]?.steps }
        let means = Dictionary(BodyProgress.meanLine(readings, from: first, calendar: calendar).map { ($0.day, $0.kilograms) },
                               uniquingKeysWith: { _, last in last })
        series[.weight] = values(.weight) { means[$0].map { unit.value(fromKilograms: $0) } }
        series[.calories] = values(.calories) { eaten[$0]?.energy.map(shown.energy.value(fromKilocalories:)) }
        series[.protein] = values(.protein) { eaten[$0]?.protein }

        var usual: [Metric: UsualRange] = [:]
        for metric in Metric.allCases where metric.hasUsual {
            usual[metric] = UsualRange.make(series[metric] ?? [], before: today, logarithmic: metric == .hrv, calendar: calendar)
        }
        let units: [Metric: String] = [
            .recovery: "", .hrv: "ms", .sleepingHeartRate: "bpm", .breathing: "/min", .sleep: "", .sleepScore: "", .steps: "",
            .strain: "", .weight: unit.rawValue, .calories: shown.energyName, .protein: "g",
        ]
        return TrendsModel(today: today, days: days, units: units, series: series, usual: usual)
    }

    func first(_ range: Range, calendar: Calendar = .current) -> Day {
        today.adding(days: -(range.rawValue - 1), calendar: calendar)
    }

    /// One metric over the range: its values and the average, low and high.
    func summary(_ metric: Metric, _ range: Range, calendar: Calendar = .current, locale: Locale = .current) -> Summary {
        let start = first(range, calendar: calendar)
        let shown = (series[metric] ?? []).filter { $0.day >= start }
        let numbers = shown.map(\.value)
        let text = { (value: Double) in Self.text(metric, value, locale: locale) }
        let own = self.usual[metric]
        return Summary(metric: metric, values: shown,
                       average: Statistics.mean(numbers).map(text), low: numbers.min().map(text), high: numbers.max().map(text),
                       usual: own, outside: own.map { range in numbers.filter { range.place($0) != .inside }.count })
    }

    struct Comparison: Equatable {
        let metric: Metric
        let values: [DayValue]
        let average: String
        let change: String?
    }

    /// Two adjacent sets of seven complete calendar days. No extrapolation from sparse weeks.
    func comparison(_ metric: Metric, calendar: Calendar = .current, locale: Locale = .current) -> Comparison? {
        let start = today.adding(days: -7, calendar: calendar)
        let previous = today.adding(days: -14, calendar: calendar)
        let all = series[metric] ?? []
        let recent = all.filter { $0.day >= start && $0.day < today }
        let past = all.filter { $0.day >= previous && $0.day < start }
        guard let mean = Statistics.mean(recent.map(\.value)) else { return nil }
        let unit = units[metric] ?? ""
        let suffix = unit.isEmpty ? "" : " " + unit
        var change: String?
        if recent.count >= 4, past.count >= 4, let baseline = Statistics.mean(past.map(\.value)) {
            let delta = mean - baseline
            let digits = [Metric.strain, .weight, .breathing].contains(metric) ? 1 : 0
            let signed = metric == .sleep ? Format.signedDuration(delta * 3600) : Format.signed(delta, digits: digits, locale: locale)
            let rounded = metric == .sleep ? (delta * 60).rounded() : (delta * pow(10, Double(digits))).rounded()
            change = rounded == 0 ? "Steady" : signed + suffix
        }
        return Comparison(metric: metric, values: recent, average: Self.text(metric, mean, locale: locale) + suffix, change: change)
    }

    // MARK: Wording

    static func tone(_ metric: Metric) -> Tone {
        switch metric {
        case .recovery: .recovery
        case .hrv, .sleepingHeartRate, .breathing: .heart
        case .sleep, .sleepScore: .sleep
        case .strain, .steps: .strain
        case .calories, .protein: .food
        case .weight: .body
        }
    }

    /// A value as the metric reads: "61", "7h 43m", "11.6", "8,412", "78.3".
    static func text(_ metric: Metric, _ value: Double, locale: Locale = .current) -> String {
        switch metric {
        case .sleep: Format.hoursMinutes(value * 3600)
        case .strain, .weight, .breathing: Format.number(value, digits: 1, locale: locale)
        default: Format.number(value, locale: locale)
        }
    }

    /// "in your usual 42–55"; nil without a usual range.
    func words(_ metric: Metric, _ value: Double, locale: Locale = .current) -> String? {
        guard let usual = self.usual[metric] else { return nil }
        let range = "\(Self.text(metric, usual.low, locale: locale))–\(Self.text(metric, usual.high, locale: locale))"
        return "\(UsualRange.words(usual.place(value))) \(range)"
    }

    /// "Average 48 ms over 28 days · 6 outside your usual", then the lowest and highest; for steps,
    /// the days at 7,000 or more.
    func footer(_ summary: Summary, locale: Locale = .current) -> String? {
        guard let average = summary.average, let low = summary.low, let high = summary.high else { return nil }
        let unit = units[summary.metric] ?? ""
        let count = summary.values.count
        var line = "Average \(average)\(unit.isEmpty ? "" : " \(unit)") over \(count) day\(count == 1 ? "" : "s")"
        if let outside = summary.outside { line += " · \(outside) outside your usual" }
        line += ".\nLowest \(low), highest \(high)."
        if summary.metric.isDailyTotal { line += " Ends yesterday, the last full day." }
        if summary.metric == .steps { line += "\n" + Self.stepsMark(summary.values.map(\.value), locale: locale) }
        return line
    }

    /// The daily steps past which a 2025 review of 57 studies found little more drop in the risk of
    /// death (Ding 2025).
    static let stepsLevel = 7_000.0

    /// "7,000 or more on 18 of 30 days: in a 2025 review, the risk of death fell little past that."
    static func stepsMark(_ steps: [Double], locale: Locale = .current) -> String {
        let reached = steps.filter { $0 >= stepsLevel }.count
        return "\(Format.number(stepsLevel, locale: locale)) or more on \(reached) of \(steps.count) day\(steps.count == 1 ? "" : "s"): "
            + "in a 2025 review, the risk of death fell little past that."
    }

    /// What shows when the range has no value: a longer range that has one, or how to get the first.
    func empty(_ metric: Metric, _ range: Range, calendar: Calendar = .current) -> String {
        let values = series[metric, default: []]
        guard let newest = values.last?.day else { return Self.first(metric) }
        let longer = newest >= first(.quarter, calendar: calendar) ? Range.quarter : .year
        return "Nothing in the last \(range.label). Try \(longer.label)."
    }

    /// How to get a metric's first value.
    static func first(_ metric: Metric) -> String {
        switch metric {
        case .recovery: "Wear your Watch to bed: your first Recovery score comes after \(Recovery.minimumNights) nights."
        case .hrv, .sleepingHeartRate, .breathing, .sleep, .sleepScore: "Wear your Watch to bed and it shows up here."
        case .strain: "Wear your Watch day and night and it shows up here."
        case .steps: "Wear your Watch or carry your phone and your steps show up here tomorrow."
        case .weight: "Log your weight on Body and it shows up here."
        case .calories, .protein: "Log what you eat on Food and it shows up here tomorrow."
        }
    }
}

extension TrendsModel {
    struct Pair: Equatable {
        let date: Day
        let recent: Double?
        let previous: Double?
        var delta: Double? {
            guard let recent, let previous else { return nil }
            return recent - previous
        }
    }

    func pairs(_ metric: Metric, calendar: Calendar = .current) -> [Pair] {
        let values = series[metric] ?? []
        return (0..<7).map { offset in
            let date = today.adding(days: offset - 7, calendar: calendar)
            let before = date.adding(days: -7, calendar: calendar)
            return Pair(date: date, recent: values.first { $0.day == date }?.value,
                        previous: values.first { $0.day == before }?.value)
        }
    }

    /// Paired comparisons exclude gaps on either side, even when both weeks have four samples.
    static func pairedChange(_ pairs: [Pair], metric: Metric, unit: String) -> String {
        let deltas = pairs.compactMap(\.delta)
        guard deltas.count >= 4, let mean = Statistics.mean(deltas) else {
            return "Need four matching weekdays · \(deltas.count) of 7 available"
        }
        let digits = [Metric.strain, .weight, .breathing].contains(metric) ? 1 : 0
        let count = " across \(deltas.count) matched days"
        if metric == .steps {
            if abs(mean) < 0.5 { return "Steady daily steps" + count }
            return Format.number(abs(mean)) + (mean < 0 ? " fewer" : " more") + " steps a day" + count
        }
        let suffix = unit.isEmpty ? "" : " " + unit
        let value = metric == .sleep ? Format.signedDuration(mean * 3600) : Format.signed(mean, digits: digits) + suffix
        return value + " on average" + count
    }

    static func explanation(_ pairs: [Pair]) -> String? {
        let deltas = pairs.compactMap(\.delta)
        guard deltas.count == 7 else { return nil }
        let total = deltas.reduce(0, +)
        guard abs(total) >= 1 else { return "Your step totals were level across both weeks." }
        let ranked = pairs.filter { ($0.delta ?? 0) * total > 0 }
            .sorted { abs($0.delta ?? 0) > abs($1.delta ?? 0) }
        let top = ranked.prefix(2)
        let days = top.map { Format.weekday($0.date, wide: true) }.joined(separator: " and ")
        let change = abs(top.compactMap(\.delta).reduce(0, +))
        return "\(days) · \(Format.number(change)) \(total < 0 ? "fewer" : "more") steps. Across all seven days, the net change was \(Format.signed(total)) steps."
    }
}
