import Foundation

/// Tags worked out from what was logged before bed, each by a stated rule, so a night counts
/// whether or not you remembered to tap. Nothing here reads the body's own measurements: the
/// bedtime is when the night's sleep began, and a mood is one you logged in Health. Pure.
enum AutoTags {
    /// Caffeine within this long before bed.
    static let caffeineWindow: TimeInterval = 8 * 3_600
    /// Food within this long before bed.
    static let mealWindow: TimeInterval = 3 * 3_600
    /// A workout ending within this long before bed.
    static let workoutWindow: TimeInterval = 4 * 3_600
    /// kcal: less than this (black coffee, tea) is not a meal.
    static let mealMinimum = 50.0

    /// One logged food, as the rules read it.
    struct Intake: Equatable {
        let time: Date
        /// kcal
        let energy: Double?
        /// mg
        let caffeine: Double?
    }

    /// What the logs hold for the night that ended on `day`.
    struct Night: Equatable {
        let day: Day
        /// When the night's sleep began; nil without a stored night.
        let bed: Date?
        /// Food eaten the day before and on the day.
        let intake: [Intake]
        /// Whether food was logged the day before, so a night without a late meal means something.
        let foodLogged: Bool
        let workouts: [WorkoutRecord]
        /// Rest mode was on the day before or on the day.
        let resting: Bool
        /// The day before's logged mood (`MoodLog.deciding`); nil when none was logged.
        var mood: MoodLog? = nil
    }

    struct Found: Equatable {
        let name: String
        /// The last caffeine or food, the workout's end, or when the mood was logged; nil for Ill.
        let time: Date?
        /// mg of caffeine in the window, for Late caffeine.
        var caffeine: Double? = nil
        /// How the day before felt, for Low mood.
        var feeling: MoodLog.Feeling? = nil
    }

    static func find(_ night: Night) -> [Found] {
        var found: [Found] = []
        if let bed = night.bed {
            let caffeine = night.intake.filter { ($0.caffeine ?? 0) > 0 && within($0.time, caffeineWindow, of: bed) }
            if let last = caffeine.map(\.time).max() {
                found.append(Found(name: TagName.lateCaffeine, time: last, caffeine: caffeine.compactMap(\.caffeine).reduce(0, +)))
            }
            let meals = night.intake.filter { ($0.energy ?? 0) >= mealMinimum && within($0.time, mealWindow, of: bed) }
            if let last = meals.map(\.time).max() {
                found.append(Found(name: TagName.lateMeal, time: last))
            }
            if let end = night.workouts.map(\.end).filter({ within($0, workoutWindow, of: bed) }).max() {
                found.append(Found(name: TagName.lateWorkout, time: end))
            }
        }
        if night.resting { found.append(Found(name: TagName.ill, time: nil)) }
        if let mood = night.mood, mood.isLow { found.append(Found(name: TagName.lowMood, time: mood.time, feeling: mood.feeling)) }
        return found
    }

    /// Whether the night can say anything for or against `name`: a food tag needs food logged and a
    /// bedtime, a workout tag a bedtime, Low mood a mood logged the day before; any other tag counts
    /// on every night.
    static func counts(_ name: String, on night: Night) -> Bool {
        if TagName.fromFood.contains(name) { return night.foodLogged && night.bed != nil }
        if name == TagName.lateWorkout { return night.bed != nil }
        if name == TagName.lowMood { return night.mood != nil }
        return true
    }

    private static func within(_ time: Date, _ window: TimeInterval, of bed: Date) -> Bool {
        time <= bed && bed.timeIntervalSince(time) <= window
    }
}

/// The owned logs the tags read, gathered by the app layer.
struct TagLogs: Equatable {
    var tags: [Day: NightTags] = [:]
    /// Food by the day it was logged on.
    var intake: [Day: [AutoTags.Intake]] = [:]
    /// Rest mode's days.
    var rest: Set<Day> = []

    /// The night that ended on `day`, as the automatic rules read it.
    func night(_ day: Day, history: ScoreHistory) -> AutoTags.Night {
        let before = day.adding(days: -1, calendar: history.calendar)
        let evening = intake[before] ?? []
        return AutoTags.Night(day: day, bed: history[day]?.sleep?.start, intake: evening + (intake[day] ?? []),
                              foodLogged: !evening.isEmpty,
                              workouts: (history[before]?.workouts ?? []) + (history[day]?.workouts ?? []),
                              resting: rest.contains(before) || rest.contains(day),
                              mood: history[before]?.moods.flatMap(MoodLog.deciding))
    }

    /// The night's automatic tags, dropped ones included, and the tags in effect: tapped, plus
    /// automatic ones not dropped.
    func onNight(_ day: Day, history: ScoreHistory) -> (found: [AutoTags.Found], effective: [String]) {
        let found = AutoTags.find(night(day, history: history))
        let record = tags[day]
        let dropped = Set(record?.dropped ?? [])
        return (found, found.map(\.name).filter { !dropped.contains($0) } + (record?.tapped ?? []))
    }
}
