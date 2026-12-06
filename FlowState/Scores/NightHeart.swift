import Foundation

/// The night's heart rate for the Sleep page: five-minute medians from falling asleep to waking,
/// and the lowest of them. Pure.
struct NightHeart: Equatable {
    struct Point: Equatable {
        let time: Date
        let bpm: Double
    }

    static let step: TimeInterval = 5 * 60
    /// Fewer points than this says too little about a night.
    static let minimumPoints = 12

    let points: [Point]
    let lowest: Point

    /// Nil with fewer than `minimumPoints` five-minute stretches holding a reading.
    static func make(_ samples: [HeartRateSample], window: DateInterval) -> NightHeart? {
        var bins: [Int: [Double]] = [:]
        for sample in samples where window.contains(sample.time) {
            bins[Int(sample.time.timeIntervalSince(window.start) / step), default: []].append(sample.bpm)
        }
        let points = bins.keys.sorted().compactMap { index -> Point? in
            Statistics.median(bins[index] ?? []).map { Point(time: window.start.addingTimeInterval((Double(index) + 0.5) * step), bpm: $0) }
        }
        guard points.count >= minimumPoints, let lowest = points.min(by: { $0.bpm < $1.bpm }) else { return nil }
        return NightHeart(points: points, lowest: lowest)
    }
}
