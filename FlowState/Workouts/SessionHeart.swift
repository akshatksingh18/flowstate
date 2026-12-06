import Foundation

/// What a stretch of the day did to your heart, for a lift session's summary: its strain on its own,
/// average and highest heart rate, and time in each zone. Pure.
struct SessionHeart: Equatable {
    /// Fewer samples than this says too little about a session.
    static let minimumSamples = 5

    /// Nil until Strain's anchors are known.
    let strain: Double?
    let average: Double
    let highest: Double
    /// Seconds in each zone, easiest first; empty without anchors.
    let zoneSeconds: [Double]

    static func make(_ samples: [HeartRateSample], interval: DateInterval, history: ScoreHistory, profile: Profile) -> SessionHeart? {
        let inside = samples.filter { interval.contains($0.time) }.sorted { $0.time < $1.time }
        guard inside.count >= minimumSamples, let highest = inside.map(\.bpm).max(),
              let average = WorkoutProgress.averageHeartRate(inside, end: interval.end) else { return nil }
        let day = Day(interval.start, calendar: history.calendar)
        guard let anchors = Strain.anchors(day, history: history, profile: profile).value else {
            return SessionHeart(strain: nil, average: average, highest: highest, zoneSeconds: [])
        }
        let quiet = Strain.quietIntensity(day, history: history, anchors: anchors).value
        let minutes = HeartRateMinutes.build(inside.map { TimedValue(start: $0.time, end: $0.end ?? $0.time, value: $0.bpm) },
                                             day: interval, excluding: [])
        return SessionHeart(
            strain: quiet.map { Strain.scale(Strain.netLoad(minutes, anchors: anchors, quiet: $0)) },
            average: average,
            highest: highest,
            zoneSeconds: WorkoutProgress.zones(inside, end: interval.end, anchors: anchors)
        )
    }
}
