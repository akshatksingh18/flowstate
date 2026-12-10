import Foundation
@testable import FlowState

/// A fixed UTC Gregorian calendar, so tests never depend on the simulator's time zone.
enum TestCalendar {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}

/// Beats whose successive intervals are `intervals` (seconds); `gaps` marks beat indexes the Watch
/// flagged as preceded by a gap.
func beats(_ intervals: [Double], gaps: Set<Int> = []) -> [HeartRateVariability.Beat] {
    var time = 0.0
    var result = [HeartRateVariability.Beat(time: 0, precededByGap: false)]
    for (offset, interval) in intervals.enumerated() {
        time += interval
        result.append(.init(time: time, precededByGap: gaps.contains(offset + 1)))
    }
    return result
}

func alternating(_ first: Double, _ second: Double, count: Int) -> [Double] {
    (0..<count).map { $0.isMultiple(of: 2) ? first : second }
}

/// A stored day holding only the values a score test sets.
func storedDay(
    _ day: Day, sleep: SleepNight? = nil, napSeconds: Double = 0, rmssd: Double? = nil, series: Int = 0,
    sleepingHeartRate: Double? = nil, respiratoryRate: Double? = nil, wristTemperature: Double? = nil,
    distance: Double? = nil, activeEnergy: Double? = nil, basalEnergy: Double? = nil,
    waking: [HeartRateMinute] = [], workouts: [WorkoutRecord] = [], steps: Double? = nil, oxygen: Double? = nil,
    exerciseMinutes: Double? = nil, daylight: Double? = nil, breathing: Double? = nil, moods: [MoodLog]? = nil,
    mindful: Double? = nil
) -> DailyInputs {
    DailyInputs(
        day: day, sleep: sleep, napCount: napSeconds > 0 ? 1 : 0, napSeconds: napSeconds,
        overnightRMSSD: rmssd, rmssdSeriesCount: series, overnightSDNN: nil, restingHeartRate: nil,
        sleepingHeartRate: sleepingHeartRate, respiratoryRate: respiratoryRate, wristTemperature: wristTemperature,
        oxygenSaturation: oxygen, steps: steps, walkingRunningDistance: distance, activeEnergy: activeEnergy,
        basalEnergy: basalEnergy, exerciseMinutes: exerciseMinutes, heartRateSampleCount: waking.count, meanHeartRate: nil,
        maxHeartRate: nil, wakingHeartRate: waking, workouts: workouts, daylightMinutes: daylight,
        breathingDisturbances: breathing, moods: moods, mindfulMinutes: mindful
    )
}

/// A main sleep with `asleepHours` asleep and `awakeMinutes` awake after falling asleep.
func night(start: Date, asleepHours: Double, awakeMinutes: Double = 0, fromWatch: Bool = true) -> SleepNight {
    SleepNight(
        start: start, end: start.addingTimeInterval(asleepHours * 3_600 + awakeMinutes * 60),
        asleepSeconds: asleepHours * 3_600, awakeSeconds: awakeMinutes * 60, stageSeconds: [:],
        interruptions: awakeMinutes > 0 ? 1 : 0, fromWatch: fromWatch
    )
}
