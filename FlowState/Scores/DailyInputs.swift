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
    /// `HKWorkoutActivityType` raw value.
    let activity: UInt
    let start: Date
    let end: Date
    /// kcal, when the workout recorded it.
    let activeEnergy: Double?
    let fromWatch: Bool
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
    /// kcal
    var activeEnergy: Double?
    /// kcal
    var basalEnergy: Double?
    var exerciseMinutes: Double?
    var workouts: [WorkoutRecord] = []
}

/// The day's score inputs, computed from Apple Health and stored with `version` so a change here
/// recomputes history instead of mixing methods. Missing data stays nil; nothing is estimated.
struct DailyInputs: Equatable, Codable {
    static let version = 1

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
    let activeEnergy: Double?
    let basalEnergy: Double?
    let exerciseMinutes: Double?
    let heartRateSampleCount: Int
    let meanHeartRate: Double?
    let maxHeartRate: Double?
    let workouts: [WorkoutRecord]

    var hasData: Bool {
        sleep != nil || heartRateSampleCount > 0 || steps != nil || activeEnergy != nil || !workouts.isEmpty
    }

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
        overnightRMSSD = Self.median(rmssds)
        rmssdSeriesCount = rmssds.count
        overnightSDNN = Self.mean(inNight(raw.sdnn))
        sleepingHeartRate = Self.mean(inNight(raw.heartRate))
        respiratoryRate = Self.mean(inNight(raw.respiratoryRate))
        oxygenSaturation = Self.mean(inNight(raw.oxygenSaturation))
        // Apple writes one wrist-temperature value per night, spanning the sleep.
        wristTemperature = Self.mean(raw.wristTemperature
            .filter { night?.intersects(DateInterval(start: $0.start, end: max($0.start, $0.end))) == true }
            .map(\.value))
        restingHeartRate = Self.mean(raw.restingHeartRate.filter { dayInterval.contains($0.start) }.map(\.value))

        let dayHeartRate = raw.heartRate.filter { dayInterval.contains($0.start) }.map(\.value)
        heartRateSampleCount = dayHeartRate.count
        meanHeartRate = Self.mean(dayHeartRate)
        maxHeartRate = dayHeartRate.max()

        steps = raw.steps
        activeEnergy = raw.activeEnergy
        basalEnergy = raw.basalEnergy
        exerciseMinutes = raw.exerciseMinutes
        workouts = raw.workouts.filter { dayInterval.contains($0.start) }.sorted { $0.start < $1.start }
    }

    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}
