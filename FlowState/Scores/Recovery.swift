import Foundation

/// Recovery, 0–100, for the main sleep that ended on a day: how far the night's HRV, sleeping heart
/// rate, sleep, respiratory rate and wrist temperature sit from your own prior nights. 50 is a usual
/// night. Rules and sources: architecture.md, Scores.
struct Recovery: Equatable {
    static let version = 1
    static let baselineNights = 60
    static let minimumNights = 14
    /// Heartbeat series inside the main sleep that HRV needs.
    static let minimumSeries = 2
    static let minimumWeight = 0.5
    /// Within ±0.5 z of usual is yellow, your normal range.
    static let bandZ = 0.5
    static let noNight = Waiting.missing("a night with your Watch on")

    enum Input: String, CaseIterable {
        case hrv, sleepingHeartRate, sleep, respiratoryRate, wristTemperature

        var weight: Double {
            switch self {
            case .hrv: 0.35
            case .sleepingHeartRate: 0.25
            case .sleep: 0.20
            case .respiratoryRate: 0.12
            case .wristTemperature: 0.08
            }
        }

        /// The value the baseline compares: ln RMSSD for HRV, minutes asleep for sleep.
        func value(_ inputs: DailyInputs) -> Double? {
            switch self {
            case .hrv:
                guard inputs.rmssdSeriesCount >= Recovery.minimumSeries, let rmssd = inputs.overnightRMSSD, rmssd > 0 else { return nil }
                return log(rmssd)
            case .sleepingHeartRate: return inputs.sleepingHeartRate
            case .sleep: return inputs.sleep.map { $0.asleepSeconds / 60 }
            case .respiratoryRate: return inputs.respiratoryRate
            case .wristTemperature: return inputs.wristTemperature
            }
        }

        /// Turns a z-score into one where + is better for recovery. A long night adds at most +1,
        /// since sleep and HRV overlap; breathing and temperature count only when they rise.
        func oriented(_ z: Double) -> Double {
            switch self {
            case .hrv: z
            case .sleepingHeartRate: -z
            case .sleep: min(z, 1)
            case .respiratoryRate, .wristTemperature: min(-z, 0)
            }
        }

        /// In the input's own unit for the screen: ms for HRV.
        func display(_ value: Double) -> Double { self == .hrv ? exp(value) : value }
    }

    enum Band: String {
        case green, yellow, red
    }

    struct Contribution: Equatable {
        let input: Input
        /// The night's value, in the input's unit.
        let value: Double
        /// The baseline centre, in the same unit.
        let usual: Double
        /// + is better for recovery, after the caps.
        let z: Double
        /// This input's part of the composite: weight × z ÷ the weights present.
        let share: Double
    }

    let score: Double
    let z: Double
    let band: Band
    /// Largest effect first.
    let contributions: [Contribution]
    /// ms, the geometric mean RMSSD of this night and the six before: the trend beside the score.
    let hrvSevenDayMean: Double?

    static func score(z: Double) -> Double { 100 / (1 + exp(-z)) }

    static func band(z: Double) -> Band { z >= bandZ ? .green : z <= -bandZ ? .red : .yellow }

    static func compute(_ day: Day, history: ScoreHistory) -> ScoreOutcome<Recovery> {
        guard let tonight = history[day], Input.hrv.value(tonight) != nil else {
            return .waiting(noNight)
        }
        let prior = history.prior(baselineNights, before: day)
        var parts: [(input: Input, value: Double, usual: Double, z: Double)] = []
        for input in Input.allCases {
            guard let value = input.value(tonight) else { continue }
            let past = prior.compactMap(input.value)
            guard let baseline = Baseline.make(past, minimumCount: minimumNights) else {
                if input == .hrv { return .waiting(.calibrating("Nights with your Watch", have: past.count, need: minimumNights)) }
                continue
            }
            guard let z = baseline.zScore(value) else {
                if input == .hrv { return .waiting(.missing("HRV that changes from night to night")) }
                continue
            }
            parts.append((input, value, baseline.center, input.oriented(z)))
        }
        let weight = parts.reduce(0) { $0 + $1.input.weight }
        guard parts.count >= 2, weight >= minimumWeight else {
            return .waiting(.missing("one more measurement with \(minimumNights) nights"))
        }
        let z = parts.reduce(0) { $0 + $1.input.weight * $1.z } / weight
        let contributions = parts.map { part in
            Contribution(
                input: part.input,
                value: part.input.display(part.value),
                usual: part.input.display(part.usual),
                z: part.z,
                share: part.input.weight * part.z / weight
            )
        }.sorted { abs($0.share) > abs($1.share) }
        let week = ([tonight] + history.prior(6, before: day)).compactMap(Input.hrv.value)
        return .ready(Recovery(
            score: score(z: z),
            z: z,
            band: band(z: z),
            contributions: contributions,
            hrvSevenDayMean: Statistics.mean(week).map { exp($0) }
        ))
    }
}
