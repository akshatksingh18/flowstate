import Foundation

/// One workout's samples, read from Apple Health when its page opens; nothing here is stored.
struct WorkoutDetail: Equatable {
    /// Distance so far, oldest first, starting at 0 when the workout starts.
    var distance: [DistancePoint] = []
    var heartRate: [HeartRateSample] = []
    var route: [RoutePoint] = []
    /// Steps the Watch counted during it.
    var steps: Double?
    var effort: WorkoutEffort?
    /// bpm your heart rate fell in the minute after, the Watch's own reading for this workout.
    var recovery: Double?
}

/// Apple's effort rating, 1 to 10: yours from the Watch after the workout, or else its estimate.
struct WorkoutEffort: Equatable {
    let value: Double
    let isEstimate: Bool

    /// Apple's words for the bands.
    var word: String {
        switch value {
        case ..<4: "Easy"
        case ..<7: "Moderate"
        case ..<9: "Hard"
        default: "All out"
        }
    }
}

/// Metres covered from the workout's start up to `time`.
struct DistancePoint: Equatable {
    let time: Date
    let metres: Double
}

struct HeartRateSample: Equatable {
    let time: Date
    let bpm: Double
    /// When it stands for a stretch of time, the stretch's end.
    var end: Date?
}

struct RoutePoint: Equatable {
    let latitude: Double
    let longitude: Double
    let time: Date
    /// Metres above sea level; nil when the Watch had no fix on height.
    var altitude: Double?
}

/// Identifies one workout in the stored history, for navigation.
struct WorkoutRef: Hashable {
    let day: Day
    let start: Date
    let activity: UInt

    init(day: Day, record: WorkoutRecord) {
        self.day = day
        start = record.start
        activity = record.activity
    }

    func matches(_ record: WorkoutRecord) -> Bool {
        record.start == start && record.activity == activity
    }
}
