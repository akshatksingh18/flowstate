import Foundation

/// A timed measurement in the unit the field documents.
struct TimedValue: Equatable {
    let start: Date
    let end: Date
    let value: Double
}

/// One beat-to-beat heartbeat series recorded by the Watch.
struct BeatSeries: Equatable {
    let start: Date
    let beats: [HeartRateVariability.Beat]
}

struct WorkoutRecord: Equatable, Codable {
    /// `HKWorkoutActivityType.running`.
    static let running: UInt = 37
    /// `HKWorkoutActivityType.walking`.
    static let walking: UInt = 52

    /// `HKWorkoutActivityType` raw value.
    let activity: UInt
    let start: Date
    let end: Date
    /// kcal, when the workout recorded it.
    let activeEnergy: Double?
    let fromWatch: Bool
    /// m walked or run, when the workout recorded it.
    let distance: Double?
    /// m climbed, from the workout's elevation-ascended metadata.
    let elevationGain: Double?
    /// bpm, the highest heart rate during the workout.
    let maxHeartRate: Double?

    init(
        activity: UInt, start: Date, end: Date, activeEnergy: Double?, fromWatch: Bool,
        distance: Double? = nil, elevationGain: Double? = nil, maxHeartRate: Double? = nil
    ) {
        self.activity = activity
        self.start = start
        self.end = end
        self.activeEnergy = activeEnergy
        self.fromWatch = fromWatch
        self.distance = distance
        self.elevationGain = elevationGain
        self.maxHeartRate = maxHeartRate
    }

    var isRun: Bool { activity == Self.running }
}

/// What Apple Health holds for one day's read window (`Day.readWindow`), as plain values, so the
/// summary below is computed and tested without HealthKit.
struct RawDay: Equatable {
    let day: Day
    var sleep: [SleepSegment] = []
    /// bpm
    var heartRate: [TimedValue] = []
    /// ms
    var sdnn: [TimedValue] = []
    /// ms, Apple's own RMSSD readings (iOS 27); empty on iOS 26
    var appleRMSSD: [TimedValue] = []
    var beatSeries: [BeatSeries] = []
    /// bpm, Apple's daily value
    var restingHeartRate: [TimedValue] = []
    /// breaths per minute
    var respiratoryRate: [TimedValue] = []
    /// °C
    var wristTemperature: [TimedValue] = []
    /// percent
    var oxygenSaturation: [TimedValue] = []
    /// Day totals from statistics queries, which deduplicate iPhone and Watch.
    var steps: Double?
    /// Steps in each hour from the day's start (23 or 25 on a clock change), deduplicated likewise.
    var hourlySteps: [Double] = []
    /// m walked or run
    var walkingRunningDistance: Double?
    /// kcal
    var activeEnergy: Double?
    /// kcal
    var basalEnergy: Double?
    var exerciseMinutes: Double?
    /// minutes in daylight, from the Watch's light sensor
    var daylightMinutes: Double?
    /// Apple's breathing disturbances an hour, one value a night
    var breathingDisturbances: [TimedValue] = []
    var workouts: [WorkoutRecord] = []
    /// State of Mind logs over the calendar day.
    var moods: [MoodLog] = []
    /// Mindful sessions overlapping the calendar day, from any app.
    var mindful: [DateInterval] = []
    /// Apple Watch's high, low and irregular rhythm notifications over the read window.
    var heartAlerts: [HeartAlert] = []
}

/// The day's score inputs, computed from Apple Health and stored with `version` so a change here
/// recomputes history instead of mixing methods. Missing data stays nil; nothing is estimated.
struct DailyInputs: Equatable, Codable {
    static let version = 4

    let day: Day
    /// The main sleep that ended this day; overnight values below come from inside it.
    let sleep: SleepNight?
    let napCount: Int
    let napSeconds: Double
    /// ms, median over the heartbeat series recorded during the main sleep
    let overnightRMSSD: Double?
    let rmssdSeriesCount: Int
    /// ms, Apple's SDNN readings during the main sleep
    let overnightSDNN: Double?
    let restingHeartRate: Double?
    let sleepingHeartRate: Double?
    let respiratoryRate: Double?
    let wristTemperature: Double?
    let oxygenSaturation: Double?
    let steps: Double?
    /// m walked or run, runs included
    let walkingRunningDistance: Double?
    let activeEnergy: Double?
    let basalEnergy: Double?
    let exerciseMinutes: Double?
    let heartRateSampleCount: Int
    let meanHeartRate: Double?
    let maxHeartRate: Double?
    /// The calendar day's heart rate outside every sleep session, per minute (Strain's input).
    let wakingHeartRate: [HeartRateMinute]
    let workouts: [WorkoutRecord]
    /// Minutes in daylight over the calendar day; nil on days stored before it was read.
    var daylightMinutes: Double? = nil
    /// Apple's breathing disturbances an hour during the main sleep; nil on nights without one,
    /// or stored before it was read.
    var breathingDisturbances: Double? = nil
    /// State of Mind logs over the calendar day, oldest first; nil on days stored before they were read.
    var moods: [MoodLog]? = nil
    /// Minutes of mindful sessions in the calendar day, overlaps counted once; 0 when read and none
    /// logged, nil on days stored before they were read.
    var mindfulMinutes: Double? = nil
    /// ms, Apple's own RMSSD readings during the main sleep (iOS 27), averaged as SDNN is. Shown
    /// beside ours on Diagnostics only; no score or baseline reads it. Nil on iOS 26.
    var appleOvernightRMSSD: Double? = nil
    /// Apple Watch's heart notifications that belong to this day (`HeartAlert.belonging`), oldest
    /// first; shown beside Recovery, never an input. Empty when read and none, nil on days stored
    /// before they were read.
    var heartAlerts: [HeartAlert]? = nil
    /// Steps in each hour from the day's start, iPhone and Watch counted once; nil on days stored
    /// before they were read.
    var hourlySteps: [Double]? = nil

    var hasData: Bool {
        sleep != nil || heartRateSampleCount > 0 || steps != nil || activeEnergy != nil || !workouts.isEmpty
    }
}

extension DailyInputs {
    init(_ raw: RawDay, calendar: Calendar = .current) {
        let nights = SleepNights.group(raw.sleep, calendar: calendar)
        let main = nights.main[raw.day]
        let naps = nights.naps[raw.day] ?? []
        let dayInterval = DateInterval(
            start: raw.day.start(calendar: calendar),
            end: raw.day.adding(days: 1, calendar: calendar).start(calendar: calendar)
        )
        let night = main?.window

        func inNight(_ values: [TimedValue]) -> [Double] {
            guard let night else { return [] }
            return values.filter { night.contains($0.start) }.map(\.value)
        }

        day = raw.day
        sleep = main
        napCount = naps.count
        napSeconds = naps.reduce(0) { $0 + $1.asleepSeconds }

        let rmssds = raw.beatSeries
            .filter { night?.contains($0.start) == true }
            .compactMap { HeartRateVariability.rmssd($0.beats) }
        overnightRMSSD = Statistics.median(rmssds)
        rmssdSeriesCount = rmssds.count
        overnightSDNN = Statistics.mean(inNight(raw.sdnn))
        appleOvernightRMSSD = Statistics.mean(inNight(raw.appleRMSSD))
        sleepingHeartRate = Statistics.mean(inNight(raw.heartRate))
        respiratoryRate = Statistics.mean(inNight(raw.respiratoryRate))
        oxygenSaturation = Statistics.mean(inNight(raw.oxygenSaturation))
        // Apple writes one wrist-temperature value per night, spanning the sleep.
        wristTemperature = Statistics.mean(raw.wristTemperature
            .filter { night?.intersects(DateInterval(start: $0.start, end: max($0.start, $0.end))) == true }
            .map(\.value))
        restingHeartRate = Statistics.mean(raw.restingHeartRate.filter { dayInterval.contains($0.start) }.map(\.value))

        let dayHeartRate = raw.heartRate.filter { dayInterval.contains($0.start) }.map(\.value)
        heartRateSampleCount = dayHeartRate.count
        meanHeartRate = Statistics.mean(dayHeartRate)
        maxHeartRate = dayHeartRate.max()
        let sessions = nights.main.values.map(\.window) + nights.naps.values.flatMap { $0.map(\.window) }
        wakingHeartRate = HeartRateMinutes.build(raw.heartRate, day: dayInterval, excluding: sessions)

        steps = raw.steps
        hourlySteps = raw.hourlySteps
        walkingRunningDistance = raw.walkingRunningDistance
        activeEnergy = raw.activeEnergy
        basalEnergy = raw.basalEnergy
        exerciseMinutes = raw.exerciseMinutes
        daylightMinutes = raw.daylightMinutes
        // One value a night, spanning the sleep, as wrist temperature.
        breathingDisturbances = Statistics.mean(raw.breathingDisturbances
            .filter { night?.intersects(DateInterval(start: $0.start, end: max($0.start, $0.end))) == true }
            .map(\.value))
        workouts = raw.workouts.filter { dayInterval.contains($0.start) }.sorted { $0.start < $1.start }
        moods = raw.moods.filter { dayInterval.contains($0.time) }.sorted { $0.time < $1.time }
        mindfulMinutes = Self.minutes(raw.mindful, in: dayInterval)
        let laterMain: [SleepNight] = nights.main.filter { $0.key > raw.day }.map(\.value)
        let laterNaps: [SleepNight] = nights.naps.filter { $0.key > raw.day }.flatMap(\.value)
        let laterSleeps = (laterMain + laterNaps).map(\.window)
        heartAlerts = HeartAlert.belonging(raw.heartAlerts, night: night, day: dayInterval, laterSleeps: laterSleeps)
    }

    /// Minutes covered by `sessions` inside `day`: two apps logging one sit count it once.
    static func minutes(_ sessions: [DateInterval], in day: DateInterval) -> Double {
        let clipped = sessions.compactMap { $0.intersection(with: day) }.sorted { $0.start < $1.start }
        var total: TimeInterval = 0
        var covered: Date?
        for session in clipped {
            let start = max(session.start, covered ?? session.start)
            if session.end > start { total += session.end.timeIntervalSince(start) }
            covered = max(covered ?? session.end, session.end)
        }
        return total / 60
    }
}
