import Foundation

/// A personal baseline: the mean and spread of one input over recent days. Scores compare a day
/// against it, and abstain while it has too few days.
struct Baseline: Equatable, Codable {
    let mean: Double
    let standardDeviation: Double
    let count: Int

    /// Sample statistics of `values`, or nil with fewer than `minimumCount` values.
    static func make(_ values: [Double], minimumCount: Int) -> Baseline? {
        guard values.count >= max(minimumCount, 2) else { return nil }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count - 1)
        return Baseline(mean: mean, standardDeviation: variance.squareRoot(), count: values.count)
    }

    /// How many standard deviations `value` sits from the mean; nil when there is no spread.
    func zScore(_ value: Double) -> Double? {
        standardDeviation > 0 ? (value - mean) / standardDeviation : nil
    }
}
