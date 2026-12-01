import Foundation

/// Pure workout analysis: splits, heart-rate zones, best efforts and the pace-at-heart-rate trend.
enum WorkoutProgress {
    // MARK: Splits and best efforts

    struct Split: Equatable {
        /// m in this split: the split length, except a shorter last one.
        let metres: Double
        let seconds: Double
        /// s per km.
        var pace: Double { seconds / metres * 1_000 }
    }

    /// A last split shorter than this is dropped.
    static let minimumLastSplit = 50.0

    /// When the distance reached `metres`, interpolated between samples.
    static func time(at metres: Double, in series: [DistancePoint]) -> Date? {
        guard let first = series.first, metres >= first.metres else { return nil }
        for (previous, next) in zip(series, series.dropFirst()) where next.metres >= metres {
            let span = next.metres - previous.metres
            let share = span > 0 ? (metres - previous.metres) / span : 1
            return previous.time.addingTimeInterval(next.time.timeIntervalSince(previous.time) * share)
        }
        return nil
    }

    /// Splits of `every` metres, plus the remainder when it is at least `minimumLastSplit`.
    static func splits(_ series: [DistancePoint], every: Double = 1_000) -> [Split] {
        guard let first = series.first, let total = series.last?.metres, every > 0 else { return [] }
        var result: [Split] = []
        var mark = first.time
        var covered = first.metres
        while covered + every <= total, let time = time(at: covered + every, in: series) {
            result.append(Split(metres: every, seconds: time.timeIntervalSince(mark)))
            mark = time
            covered += every
        }
        if let last = series.last, total - covered >= minimumLastSplit {
            result.append(Split(metres: total - covered, seconds: last.time.timeIntervalSince(mark)))
        }
        return result
    }

    /// The fastest time over `metres` starting at any sample; nil when the workout is shorter.
    static func bestEffort(_ series: [DistancePoint], metres: Double) -> Double? {
        guard metres > 0, let first = series.first, let total = series.last?.metres, total - first.metres >= metres else { return nil }
        var best: Double?
        var end = 1
        for start in series where start.metres + metres <= total {
            let target = start.metres + metres
            while end < series.count - 1 && series[end].metres < target { end += 1 }
            let previous = series[end - 1], next = series[end]
            let span = next.metres - previous.metres
            let share = span > 0 ? (target - previous.metres) / span : 1
            let seconds = previous.time.timeIntervalSince(start.time) + next.time.timeIntervalSince(previous.time) * share
            if best.map({ seconds < $0 }) ?? true { best = seconds }
        }
        return best
    }

    // MARK: Heart rate

    /// A sample counts for the time until the next one, up to this many seconds or its own length
    /// when that is longer.
    static let longestSampleGap = 30.0

    /// Each sample with the seconds it stands for.
    static func weighted(_ samples: [HeartRateSample], end: Date) -> [(bpm: Double, seconds: Double)] {
        samples.enumerated().map { index, sample in
            let next = index + 1 < samples.count ? samples[index + 1].time : end
            let cover = max(longestSampleGap, sample.end?.timeIntervalSince(sample.time) ?? 0)
            return (sample.bpm, min(cover, max(0, next.timeIntervalSince(sample.time))))
        }
    }

    static func averageHeartRate(_ samples: [HeartRateSample], end: Date) -> Double? {
        let parts = weighted(samples, end: end)
        let seconds = parts.reduce(0) { $0 + $1.seconds }
        guard seconds > 0 else { return nil }
        return parts.reduce(0) { $0 + $1.bpm * $1.seconds } / seconds
    }

    /// Zone floors as fractions of heart-rate reserve: Z1 below 60%, Z5 from 90%.
    static let zoneFloors = [0.6, 0.7, 0.8, 0.9]

    /// Seconds in each of the five zones of heart-rate reserve (Karvonen).
    static func zones(_ samples: [HeartRateSample], end: Date, anchors: Strain.Anchors) -> [Double] {
        var seconds = [Double](repeating: 0, count: zoneFloors.count + 1)
        for part in weighted(samples, end: end) {
            let intensity = anchors.intensity(part.bpm)
            let zone = zoneFloors.lastIndex { intensity >= $0 }.map { $0 + 1 } ?? 0
            seconds[zone] += part.seconds
        }
        return seconds
    }

    // MARK: Pace at the same heart rate

    /// One run's pace and heart rate, from the stored day: the Watch's waking minutes inside it.
    struct RunEffort: Equatable {
        let day: Day
        /// s per km over the whole run.
        let pace: Double
        let heartRate: Double
    }

    static let minimumRunMinutes = 15.0
    static let maximumRunMinutes = 90.0
    /// Share of the run's minutes that must have a heart rate.
    static let minimumCover = 0.8
    /// bpm above rest below which the scaling is too unstable to use.
    static let minimumReserveUsed = 20.0

    /// Runs of 15–90 minutes with distance and at least 80% heart-rate cover.
    static func runEfforts(_ days: [DailyInputs], calendar: Calendar) -> [RunEffort] {
        days.flatMap { inputs -> [RunEffort] in
            let dayStart = inputs.day.start(calendar: calendar)
            return inputs.workouts.compactMap { record in
                let seconds = record.end.timeIntervalSince(record.start)
                guard record.activity == WorkoutRecord.running,
                      let metres = record.distance, metres > 0,
                      seconds >= minimumRunMinutes * 60, seconds <= maximumRunMinutes * 60 else { return nil }
                let inside = inputs.wakingHeartRate.filter {
                    let time = dayStart.addingTimeInterval(Double($0.minute) * 60)
                    return time >= record.start && time < record.end
                }
                guard Double(inside.count) >= minimumCover * seconds / 60, let mean = Statistics.mean(inside.map(\.bpm)) else { return nil }
                return RunEffort(day: inputs.day, pace: seconds / metres * 1_000, heartRate: mean)
            }
        }
    }

    /// The pace this run would have had at `reference` bpm. On flat ground running VO2 above rest
    /// is proportional to speed (ACSM), and the share of heart-rate reserve tracks the share of
    /// VO2 reserve (Swain & Leutholtz 1997), so speed scales with heart rate above rest.
    static func pace(_ effort: RunEffort, at reference: Double, resting: Double) -> Double? {
        let used = effort.heartRate - resting
        guard used >= minimumReserveUsed, reference > resting else { return nil }
        return effort.pace * used / (reference - resting)
    }

    struct WeekPace: Equatable {
        let weekStart: Day
        /// s per km at the reference heart rate, the mean of the week's runs.
        let pace: Double
        let runs: Int
    }

    /// The reference heart rate: the median run heart rate, to the nearest 5 bpm.
    static func referenceHeartRate(_ efforts: [RunEffort]) -> Double? {
        Statistics.median(efforts.map(\.heartRate)).map { ($0 / 5).rounded() * 5 }
    }

    /// Each week's mean pace at `reference`, oldest first, for weeks with a usable run.
    static func weeklyPace(
        _ efforts: [RunEffort], reference: Double, resting: Double, weekday: Int, calendar: Calendar
    ) -> [WeekPace] {
        let grouped = Dictionary(grouping: efforts) { $0.day.weekStart(weekday: weekday, calendar: calendar) }
        return grouped.compactMap { start, runs in
            let paces = runs.compactMap { pace($0, at: reference, resting: resting) }
            return Statistics.mean(paces).map { WeekPace(weekStart: start, pace: $0, runs: paces.count) }
        }
        .sorted { $0.weekStart < $1.weekStart }
    }
}
