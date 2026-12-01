import Foundation

/// One minute of waking heart rate: minutes since the day's start and the time-weighted mean bpm.
/// Encoded as a `[minute, bpm]` pair to keep a day's stored row small.
struct HeartRateMinute: Equatable, Codable {
    let minute: Int
    let bpm: Double

    init(minute: Int, bpm: Double) {
        self.minute = minute
        self.bpm = bpm
    }

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        minute = try container.decode(Int.self)
        bpm = try container.decode(Double.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(minute)
        try container.encode(bpm)
    }
}

/// Turns sparse heart-rate samples into per-minute values for Strain. Each sample covers the time
/// until the next one, at most 10 minutes or its own length when that is longer, so resting
/// readings minutes apart count for the time they plausibly cover and workout readings seconds
/// apart count in full.
enum HeartRateMinutes {
    static let maximumCover: TimeInterval = 600
    /// A minute counts once samples cover at least half of it.
    static let minimumCover: TimeInterval = 30

    /// Per-minute values from the samples starting inside `day`, with every interval in
    /// `excluded` (the sleep sessions) cut out.
    static func build(_ samples: [TimedValue], day: DateInterval, excluding excluded: [DateInterval]) -> [HeartRateMinute] {
        let sorted = samples.filter { $0.start >= day.start && $0.start < day.end }.sorted { $0.start < $1.start }
        let count = Int((day.duration / 60).rounded(.up))
        var covered = [Double](repeating: 0, count: count)
        var weighted = [Double](repeating: 0, count: count)
        for (index, sample) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1].start : day.end
            let end = min(next, max(sample.start.addingTimeInterval(maximumCover), sample.end), day.end)
            for piece in subtract(excluded, from: DateInterval(start: sample.start, end: max(sample.start, end))) {
                var time = piece.start
                while time < piece.end {
                    let minute = Int(time.timeIntervalSince(day.start) / 60)
                    guard minute < count else { break }
                    let boundary = min(piece.end, day.start.addingTimeInterval(Double(minute + 1) * 60))
                    let seconds = boundary.timeIntervalSince(time)
                    covered[minute] += seconds
                    weighted[minute] += seconds * sample.value
                    time = boundary
                }
            }
        }
        return (0..<count).compactMap { minute in
            covered[minute] >= minimumCover ? HeartRateMinute(minute: minute, bpm: weighted[minute] / covered[minute]) : nil
        }
    }

    /// The parts of `interval` outside every interval in `holes`.
    static func subtract(_ holes: [DateInterval], from interval: DateInterval) -> [DateInterval] {
        var pieces = [interval]
        for hole in holes {
            pieces = pieces.flatMap { piece -> [DateInterval] in
                guard hole.start < piece.end, hole.end > piece.start else { return [piece] }
                var kept: [DateInterval] = []
                if hole.start > piece.start { kept.append(DateInterval(start: piece.start, end: hole.start)) }
                if hole.end < piece.end { kept.append(DateInterval(start: hole.end, end: piece.end)) }
                return kept
            }
        }
        return pieces
    }
}
