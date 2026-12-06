import Foundation

/// A run or walk along its length: pace, heart rate and height every few seconds for the run
/// page's chart, and each route segment's pace from fast to slow for its coloured route. Pure.
enum RunTrace {
    struct Point: Equatable {
        /// Metres from the start.
        let metres: Double
        /// Seconds per km; nil while stopped.
        let pace: Double?
        let heartRate: Double?
        /// Metres above sea level, from the route.
        let altitude: Double?
    }

    /// Seconds between points, and the span a pace is read over.
    static let step: TimeInterval = 15
    static let window: TimeInterval = 60
    /// Slower than 20 min/km counts as stopped.
    static let slowest = 1_200.0

    /// The workout every `step` seconds; empty without a distance series.
    static func points(_ detail: WorkoutDetail, start: Date, end: Date) -> [Point] {
        let distance = detail.distance.sorted { $0.time < $1.time }
        guard distance.count >= 2, end > start else { return [] }
        let heartRate = detail.heartRate.sorted { $0.time < $1.time }
        let heights = detail.route.compactMap { point in point.altitude.map { (time: point.time, metres: $0) } }
        var points: [Point] = []
        var time = start
        while time <= end {
            let from = max(start, time.addingTimeInterval(-window / 2)), to = min(end, time.addingTimeInterval(window / 2))
            let covered = metres(distance, at: to) - metres(distance, at: from)
            let seconds = to.timeIntervalSince(from)
            let pace = covered > 0 && seconds > 0 ? seconds / covered * 1_000 : nil
            points.append(Point(
                metres: metres(distance, at: time),
                pace: pace.flatMap { $0 <= slowest ? $0 : nil },
                heartRate: nearest(heartRate.map { ($0.time, $0.bpm) }, to: time),
                altitude: nearest(heights.map { ($0.time, $0.metres) }, to: time)
            ))
            time = time.addingTimeInterval(step)
        }
        return points
    }

    /// Each route segment's pace as a share from 0 (the run's fast end) to 1 (its slow end), read
    /// over `window` from the route's own positions. The 10th and 90th percentiles are the ends, so
    /// one stop doesn't wash out the rest; a segment without movement counts as slow.
    static func shares(_ route: [RoutePoint]) -> [Double] {
        guard route.count >= 2 else { return [] }
        var along = [0.0]
        for index in 1..<route.count { along.append(along[index - 1] + metres(route[index - 1], route[index])) }
        var low = 0, high = 0
        let paces = (0..<(route.count - 1)).map { segment -> Double? in
            let middle = route[segment].time.addingTimeInterval(route[segment + 1].time.timeIntervalSince(route[segment].time) / 2)
            while low < route.count - 1, route[low].time < middle.addingTimeInterval(-window / 2) { low += 1 }
            while high < route.count - 1, route[high + 1].time <= middle.addingTimeInterval(window / 2) { high += 1 }
            let first = min(low, segment), last = max(high, segment + 1)
            let seconds = route[last].time.timeIntervalSince(route[first].time)
            let covered = along[last] - along[first]
            guard seconds > 0, covered > 0 else { return nil }
            let pace = seconds / covered * 1_000
            return pace <= slowest ? pace : nil
        }
        let sorted = paces.compactMap { $0 }.sorted()
        guard let fast = percentile(sorted, 0.1), let slow = percentile(sorted, 0.9) else { return paces.map { _ in 0.5 } }
        return paces.map { pace in
            guard let pace else { return 1 }
            return slow > fast ? min(1, max(0, (pace - fast) / (slow - fast))) : 0.5
        }
    }

    /// Steps a minute over the whole workout; nil without steps.
    static func cadence(steps: Double?, seconds: TimeInterval) -> Double? {
        guard let steps, steps > 0, seconds >= 60 else { return nil }
        return steps / (seconds / 60)
    }

    /// Metres between two positions on the globe (haversine).
    static func metres(_ a: RoutePoint, _ b: RoutePoint) -> Double {
        let radius = 6_371_000.0
        let lat1 = a.latitude * .pi / 180, lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1, dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * radius * asin(min(1, h.squareRoot()))
    }

    /// The distance covered by `time`, between the series' points.
    private static func metres(_ series: [DistancePoint], at time: Date) -> Double {
        guard let first = series.first, let last = series.last else { return 0 }
        if time <= first.time { return first.metres }
        if time >= last.time { return last.metres }
        let after = series.firstIndex { $0.time >= time } ?? series.count - 1
        let before = series[max(0, after - 1)], next = series[after]
        let span = next.time.timeIntervalSince(before.time)
        guard span > 0 else { return next.metres }
        return before.metres + (next.metres - before.metres) * time.timeIntervalSince(before.time) / span
    }

    /// The value nearest `time`, within half a window; nil when none is that close.
    private static func nearest(_ values: [(Date, Double)], to time: Date) -> Double? {
        guard let index = values.indices.min(by: { abs(values[$0].0.timeIntervalSince(time)) < abs(values[$1].0.timeIntervalSince(time)) }),
              abs(values[index].0.timeIntervalSince(time)) <= window / 2 else { return nil }
        return values[index].1
    }

    private static func percentile(_ sorted: [Double], _ share: Double) -> Double? {
        guard !sorted.isEmpty else { return nil }
        return sorted[min(sorted.count - 1, Int((Double(sorted.count - 1) * share).rounded()))]
    }
}
