import Foundation

/// A personal baseline: the robust centre and spread of one input over prior days. Scores compare
/// a day against it, and abstain while it has too few days.
struct Baseline: Equatable, Codable {
    /// Scales the median absolute deviation to the standard deviation of normal data.
    static let madScale = 1.4826

    /// The median; the mean when the spread falls back to the standard deviation.
    let center: Double
    /// MAD × 1.4826; the sample standard deviation when MAD is 0.
    let spread: Double
    let count: Int

    /// Nil with fewer than `minimumCount` values, and always with fewer than two.
    static func make(_ values: [Double], minimumCount: Int) -> Baseline? {
        guard values.count >= max(minimumCount, 2), let median = Statistics.median(values) else { return nil }
        let mad = Statistics.median(values.map { abs($0 - median) }) ?? 0
        if mad > 0 {
            return Baseline(center: median, spread: mad * madScale, count: values.count)
        }
        guard let mean = Statistics.mean(values), let deviation = Statistics.standardDeviation(values) else { return nil }
        return Baseline(center: mean, spread: deviation, count: values.count)
    }

    /// How many spreads `value` sits from the centre; nil when there is no spread.
    func zScore(_ value: Double) -> Double? {
        spread > 0 ? (value - center) / spread : nil
    }
}
