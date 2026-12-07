import Foundation

/// How much of the last four weeks' running was easy (heart-rate zones 1–2, under 70% of reserve)
/// and how much harder (zones 3–5), from the Watch's stored minutes inside each run.
struct RunIntensity: Equatable {
    struct Week: Equatable {
        let start: Day
        /// Seconds of running in zones 1–2 and in zones 3–5.
        let easy: Double
        let hard: Double
    }

    static let weekCount = 4
    /// The top of zone 2 as a share of heart-rate reserve.
    static let easyBelow = WorkoutProgress.zoneFloors[1]
    /// Fewer running minutes with a heart rate than this over the weeks shows nothing.
    static let minimumMinutes = 60.0

    /// Oldest first, one per week, weeks without a run included.
    let weeks: [Week]
    let runs: Int

    var easy: Double { weeks.reduce(0) { $0 + $1.easy } }
    var hard: Double { weeks.reduce(0) { $0 + $1.hard } }

    /// Whole percent easy; the two shares add to 100.
    var easyPercent: Int {
        let total = easy + hard
        return total > 0 ? Int((easy / total * 100).rounded()) : 0
    }

    /// "78% easy, 22% harder"
    var headline: String { "\(easyPercent)% easy, \(100 - easyPercent)% harder" }

    /// nil with fewer than `minimumMinutes` running minutes that have a heart rate.
    static func make(_ inputs: [DailyInputs], anchors: Strain.Anchors, today: Day, weekday: Int,
                     calendar: Calendar) -> RunIntensity? {
        let first = today.weekStart(weekday: weekday, calendar: calendar).adding(days: -7 * (weekCount - 1), calendar: calendar)
        let starts = (0..<weekCount).map { first.adding(days: 7 * $0, calendar: calendar) }
        var easy = [Double](repeating: 0, count: weekCount), hard = easy
        var runs = 0
        for day in inputs where day.day >= first && day.day <= today {
            let dayStart = day.day.start(calendar: calendar)
            let week = day.day.weekStart(weekday: weekday, calendar: calendar)
            guard let index = starts.firstIndex(of: week) else { continue }
            for record in day.workouts where record.activity == WorkoutRecord.running {
                let inside = day.wakingHeartRate.filter {
                    let time = dayStart.addingTimeInterval(Double($0.minute) * 60)
                    return time >= record.start && time < record.end
                }
                guard !inside.isEmpty else { continue }
                runs += 1
                for minute in inside {
                    if anchors.intensity(minute.bpm) < easyBelow { easy[index] += 60 } else { hard[index] += 60 }
                }
            }
        }
        guard (easy.reduce(0, +) + hard.reduce(0, +)) / 60 >= minimumMinutes else { return nil }
        let weeks = starts.indices.map { Week(start: starts[$0], easy: easy[$0], hard: hard[$0]) }
        return RunIntensity(weeks: weeks, runs: runs)
    }
}
