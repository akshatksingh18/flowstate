import Foundation

/// FlowState's Strain, 0–21: the day's heart-rate load above your quiet waking level, on a log
/// scale. An index, not a measured cost, and not WHOOP's number. Rules and sources:
/// scores.md.
struct Strain: Equatable {
    static let version = 1
    static let restingNights = 60
    static let minimumRestingNights = 14
    static let maximumHeartRateDays = 180
    static let quietDays = 30
    static let minimumQuietDays = 7
    static let quietCap = 0.40
    /// Measured waking minutes a day needs, today and in the quiet-waking history.
    static let minimumMinutes = 60
    /// Net load that reaches 21.
    static let loadCap = 400.0
    static let curvature = 14.0

    /// The heart rates that turn a reading into intensity, and the sex-specific load curve.
    struct Anchors: Equatable {
        let restingHeartRate: Double
        let maximumHeartRate: Double
        let sex: Profile.Sex

        /// Fraction of heart-rate reserve, 0–1.
        func intensity(_ bpm: Double) -> Double {
            min(1, max(0, (bpm - restingHeartRate) / (maximumHeartRate - restingHeartRate)))
        }

        /// Banister's load per minute at intensity x: x · k·e^(b·x).
        func load(_ x: Double) -> Double {
            let (k, b) = sex == .male ? (0.64, 1.92) : (0.86, 1.67)
            return x * k * exp(b * x)
        }
    }

    struct Workout: Equatable {
        let record: WorkoutRecord
        let minutes: Int
        let netLoad: Double
        let strain: Double
    }

    let strain: Double
    let netLoad: Double
    let anchors: Anchors
    /// The quiet waking intensity whose load every minute subtracts.
    let quietIntensity: Double
    let measuredMinutes: Int
    let workoutMinutes: Int
    let workouts: [Workout]

    /// 21 · ln(1 + 14u) / ln 15, with u the net load as a share of the cap.
    static func scale(_ netLoad: Double) -> Double {
        let share = min(1, max(0, netLoad / loadCap))
        return 21 * log(1 + curvature * share) / log(1 + curvature)
    }

    /// Σ max(0, load(x) − load(quiet)) over the minutes.
    static func netLoad(_ minutes: [HeartRateMinute], anchors: Anchors, quiet: Double) -> Double {
        let floor = anchors.load(quiet)
        return minutes.reduce(0) { $0 + max(0, anchors.load(anchors.intensity($1.bpm)) - floor) }
    }

    /// Resting HR is the median sleeping HR of the prior nights (Recovery's baseline); maximum HR
    /// is the higher of Tanaka's 208 − 0.7·age and the highest workout HR of the last 180 days.
    static func anchors(_ day: Day, history: ScoreHistory, profile: Profile) -> ScoreOutcome<Anchors> {
        guard let sex = profile.sex else { return .waiting(.missing("biological sex in Apple Health")) }
        guard let age = profile.age(on: day) else { return .waiting(.missing("date of birth in Apple Health")) }
        let resting = history.prior(restingNights, before: day).compactMap(\.sleepingHeartRate)
        guard resting.count >= minimumRestingNights, let rest = Statistics.median(resting) else {
            return .waiting(.calibrating("Nights with your Watch", have: resting.count, need: minimumRestingNights))
        }
        let days = (history[day].map { [$0] } ?? []) + history.prior(maximumHeartRateDays, before: day)
        let workoutMaximum = days.flatMap(\.workouts).compactMap(\.maxHeartRate).max() ?? 0
        let maximum = max(208 - 0.7 * Double(age), workoutMaximum)
        guard maximum > rest else { return .waiting(.missing("a maximum heart rate above resting")) }
        return .ready(Anchors(restingHeartRate: rest, maximumHeartRate: maximum, sex: sex))
    }

    /// The median of each prior day's median waking intensity over 30 days, capped at 0.40.
    /// Intensity never falls as heart rate rises, so a day's middle intensities are those of its
    /// middle heart rates, which the history sorts once.
    static func quietIntensity(_ day: Day, history: ScoreHistory, anchors: Anchors) -> ScoreOutcome<Double> {
        let medians = history.prior(quietDays, before: day).compactMap { inputs -> Double? in
            guard inputs.wakingHeartRate.count >= minimumMinutes, let middle = history.wakingMiddle(inputs.day) else { return nil }
            return (anchors.intensity(middle.low) + anchors.intensity(middle.high)) / 2
        }
        guard medians.count >= minimumQuietDays, let quiet = Statistics.median(medians) else {
            return .waiting(.calibrating("Days with your Watch", have: medians.count, need: minimumQuietDays))
        }
        return .ready(min(quiet, quietCap))
    }

    static func compute(_ day: Day, history: ScoreHistory, profile: Profile) -> ScoreOutcome<Strain> {
        let anchors: Anchors
        switch Self.anchors(day, history: history, profile: profile) {
        case .ready(let value): anchors = value
        case .waiting(let reason): return .waiting(reason)
        }
        let quiet: Double
        switch quietIntensity(day, history: history, anchors: anchors) {
        case .ready(let value): quiet = value
        case .waiting(let reason): return .waiting(reason)
        }
        let minutes = history[day]?.wakingHeartRate ?? []
        guard minutes.count >= minimumMinutes else {
            return .waiting(.calibrating("Minutes of heart rate today", have: minutes.count, need: minimumMinutes))
        }
        let dayStart = day.start(calendar: history.calendar)
        func inside(_ record: WorkoutRecord, _ minute: HeartRateMinute) -> Bool {
            let time = dayStart.addingTimeInterval(Double(minute.minute) * 60)
            return time >= record.start && time < record.end
        }
        let records = history[day]?.workouts ?? []
        let workouts = records.map { record -> Workout in
            let own = minutes.filter { inside(record, $0) }
            let load = netLoad(own, anchors: anchors, quiet: quiet)
            return Workout(record: record, minutes: own.count, netLoad: load, strain: scale(load))
        }
        let load = netLoad(minutes, anchors: anchors, quiet: quiet)
        return .ready(Strain(
            strain: scale(load),
            netLoad: load,
            anchors: anchors,
            quietIntensity: quiet,
            measuredMinutes: minutes.count,
            workoutMinutes: minutes.filter { minute in records.contains { inside($0, minute) } }.count,
            workouts: workouts
        ))
    }
}
