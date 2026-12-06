import Foundation

/// Last night's vitals against your own range, like Apple's Vitals app, which keeps its own from
/// other apps. A range is the median of the 60 nights before, two spreads either side (about 19
/// nights in 20), never narrower than a floor, so a steady stretch doesn't flag small changes. Out
/// of range means unusual for you, never ill. Blood oxygen shows but never counts: the Watch reads
/// it to ±4%. Rules: scores.md. Pure.
enum Vitals {
    enum Kind: String, CaseIterable {
        case sleepingHeartRate = "Sleeping heart rate"
        case hrv = "HRV"
        case breathing = "Breathing rate"
        case temperature = "Wrist temperature"
        case oxygen = "Blood oxygen"

        /// The night's value: bpm, ms, breaths a minute, °C, percent.
        func value(_ inputs: DailyInputs) -> Double? {
            switch self {
            case .sleepingHeartRate: inputs.sleepingHeartRate
            case .hrv: Recovery.Input.hrv.value(inputs).map { exp($0) }
            case .breathing: inputs.respiratoryRate
            case .temperature: inputs.wristTemperature
            case .oxygen: inputs.oxygenSaturation
            }
        }

        /// The narrowest half-range, in the unit (HRV on its log scale).
        var floor: Double {
            switch self {
            case .sleepingHeartRate: 2
            case .hrv: 0.1
            case .breathing: 0.5
            case .temperature: 0.3
            case .oxygen: 1
            }
        }

        /// Whether being out of range counts toward the night's tally.
        var counts: Bool { self != .oxygen }
        /// HRV is compared on its log scale, as Recovery does.
        var isLogarithmic: Bool { self == .hrv }
    }

    enum Side: Equatable {
        case below, inside, above
    }

    struct Reading: Equatable {
        let kind: Kind
        let value: Double
        /// The range in the value's unit; nil until enough nights.
        let low: Double?
        let high: Double?
        /// The middle of the range: wrist temperature reads as a change from it.
        let center: Double?

        var side: Side? {
            guard let low, let high else { return nil }
            return value < low ? .below : value > high ? .above : .inside
        }

        var isOut: Bool { kind.counts && side.map { $0 != .inside } == true }
    }

    static let nights = 60
    static let minimumNights = 14
    static let spreads = 2.0
    /// Out-of-range vitals that make Today say so.
    static let todayCount = 2

    /// The night ending `day`'s vitals, in `Kind` order; the ones it has no value for are left out.
    static func read(_ day: Day, history: ScoreHistory) -> [Reading] {
        guard let night = history[day] else { return [] }
        let prior = history.prior(nights, before: day)
        return Kind.allCases.compactMap { kind in
            guard let value = kind.value(night) else { return nil }
            let past = prior.compactMap(kind.value)
            let scaled = kind.isLogarithmic ? past.filter { $0 > 0 }.map { log($0) } : past
            guard let baseline = Baseline.make(scaled, minimumCount: minimumNights) else {
                return Reading(kind: kind, value: value, low: nil, high: nil, center: nil)
            }
            let half = max(kind.floor, spreads * baseline.spread)
            if kind.isLogarithmic {
                return Reading(kind: kind, value: value, low: exp(baseline.center - half), high: exp(baseline.center + half),
                               center: exp(baseline.center))
            }
            return Reading(kind: kind, value: value, low: baseline.center - half, high: baseline.center + half, center: baseline.center)
        }
    }

    /// The readings that count and sit outside their range.
    static func outside(_ readings: [Reading]) -> [Reading] {
        readings.filter(\.isOut)
    }
}
