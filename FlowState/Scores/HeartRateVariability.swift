import Foundation

/// RMSSD from the Watch's beat-to-beat heartbeat series. Apple exposes only SDNN as a ready value
/// on iOS 26; RMSSD (the measure WHOOP used) is computed here from beat times.
enum HeartRateVariability {
    struct Beat: Equatable {
        /// Seconds since the series started.
        let time: TimeInterval
        /// True when the Watch lost beats just before this one, so the interval to the previous
        /// beat is not a real RR interval.
        let precededByGap: Bool
    }

    /// RR intervals outside this range (in seconds, 30 to 200 bpm) are not physiological.
    static let plausibleInterval: ClosedRange<Double> = 0.3...2.0
    /// An interval differing from the previous accepted one by more than this fraction is treated
    /// as an artifact (ectopic or missed beat).
    static let artifactThreshold = 0.2
    /// Fewer successive differences than this gives no value rather than a noisy one.
    static let minimumDifferences = 20

    /// RMSSD in milliseconds, or nil when too few clean intervals remain.
    static func rmssd(_ beats: [Beat]) -> Double? {
        var squares: [Double] = []
        var previous: Double?
        for (index, beat) in beats.enumerated() where index > 0 {
            guard !beat.precededByGap else { previous = nil; continue }
            let interval = beat.time - beats[index - 1].time
            guard plausibleInterval.contains(interval) else { previous = nil; continue }
            if let last = previous {
                guard abs(interval - last) <= artifactThreshold * last else { previous = nil; continue }
                let difference = (interval - last) * 1000
                squares.append(difference * difference)
            }
            previous = interval
        }
        guard squares.count >= minimumDifferences else { return nil }
        return (squares.reduce(0, +) / Double(squares.count)).squareRoot()
    }
}
