import Foundation

/// One workout's samples, read from Apple Health when its page opens; nothing here is stored.
struct WorkoutDetail: Equatable {
    /// Distance so far, oldest first, starting at 0 when the workout starts.
    var distance: [DistancePoint] = []
    var heartRate: [HeartRateSample] = []
    var route: [RoutePoint] = []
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
