import Foundation

/// One reading of Apple's cardio fitness (VO2 max, mL/kg/min), of heart-rate recovery (bpm fallen
/// in the minute after a workout) or of walking heart rate (Apple's daily average while walking, bpm).
struct FitnessPoint: Equatable, Sendable {
    let date: Date
    let value: Double
}

/// Cardio fitness and heart-rate recovery as trends, not levels: the Watch's VO2 max reads about
/// 6 mL/kg/min low with 13.3% error (doi:10.1371/journal.pone.0323741), so the change over months is
/// what it can tell. Each extra MET of fitness goes with 11–17% lower mortality
/// (doi:10.1136/bjsports-2023-107849); a slow heart-rate recovery, with a hazard ratio of 1.68
/// (doi:10.1161/JAHA.117.005505). Pure.
enum Fitness {
    /// The span a change is read over.
    static let trendDays = 90
    /// A change needs readings this many days apart and at least `minimumReadings` of them.
    static let minimumSpanDays = 30
    static let minimumReadings = 3
    /// Changes smaller than these read as steady.
    static let steadyVO2 = 0.5
    static let steadyRecovery = 2.0
    static let steadyWalking = 1.0
    /// A one-minute heart-rate recovery of 12 bpm or less is the slow band in the studies.
    static let slowRecovery = 12.0

    /// The change over the last `trendDays`: the least-squares line through the readings, from its
    /// first reading's day to its last; nil with too few readings or too short a span.
    static func change(_ points: [FitnessPoint], now: Date, days: Int = trendDays) -> Double? {
        let start = now.addingTimeInterval(-Double(days) * 86_400)
        let recent = points.filter { $0.date >= start && $0.date <= now }
        guard recent.count >= minimumReadings, let first = recent.map(\.date).min(), let last = recent.map(\.date).max(),
              last.timeIntervalSince(first) >= Double(minimumSpanDays) * 86_400 else { return nil }
        let xs = recent.map { $0.date.timeIntervalSince(first) / 86_400 }
        let ys = recent.map(\.value)
        let meanX = xs.reduce(0, +) / Double(xs.count), meanY = ys.reduce(0, +) / Double(ys.count)
        let spread = zip(xs, xs).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanX) }
        guard spread > 0 else { return nil }
        let slope = zip(xs, ys).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) } / spread
        return slope * last.timeIntervalSince(first) / 86_400
    }

    /// The median of each 7 days' readings, counted back from the last, at the middle of those days;
    /// a line through these reads clearer than one through every workout's reading.
    static func weekly(_ points: [FitnessPoint]) -> [FitnessPoint] {
        guard let last = points.map(\.date).max() else { return [] }
        let week = 7 * 86_400.0
        let byWeek = Dictionary(grouping: points) { Int(last.timeIntervalSince($0.date) / week) }
        return byWeek.keys.sorted(by: >).compactMap { index in
            Statistics.median(byWeek[index]?.map(\.value) ?? []).map {
                FitnessPoint(date: last.addingTimeInterval(-(Double(index) + 0.5) * week), value: $0)
            }
        }
    }

    /// The median of the readings in the last `trendDays`.
    static func usual(_ points: [FitnessPoint], now: Date, days: Int = trendDays) -> Double? {
        let start = now.addingTimeInterval(-Double(days) * 86_400)
        return Statistics.median(points.filter { $0.date >= start && $0.date <= now }.map(\.value))
    }

    /// The middle half of measured treadmill VO2 max for a sex and age decade (25th, 50th and 75th
    /// percentiles, mL/kg/min), from 7,783 US tests in the FRIEND registry
    /// (doi 10.1016/j.mayocp.2015.07.026).
    struct Reference: Equatable {
        let low: Double
        let middle: Double
        let high: Double
        /// "men 30–39"
        let group: String
    }

    static let friendMen: [[Double]] = [[40.1, 48.0, 55.2], [35.9, 42.4, 49.2], [31.9, 37.8, 45.0], [27.1, 32.6, 39.7], [23.7, 28.2, 34.5], [20.4, 24.4, 30.4]]
    static let friendWomen: [[Double]] = [[30.5, 37.6, 44.7], [25.3, 30.2, 36.1], [22.1, 26.7, 32.4], [19.9, 23.4, 27.6], [17.2, 20.0, 23.8], [15.6, 18.3, 20.8]]

    /// Nil without both age and sex, or outside 20 to 79.
    static func reference(age: Int?, sex: Profile.Sex?) -> Reference? {
        guard let age, let sex, (20...79).contains(age) else { return nil }
        let decade = age / 10 - 2
        let row = (sex == .male ? friendMen : friendWomen)[decade]
        return Reference(low: row[0], middle: row[1], high: row[2],
                         group: "\(sex == .male ? "men" : "women") \(decade * 10 + 20)–\(decade * 10 + 29)")
    }
}
