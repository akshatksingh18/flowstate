import Foundation

extension DemoData {
    /// Synthetic State of Mind logs: a pleasant moment this morning at 08:10, an unpleasant day logged
    /// in the evening every fifth day (so Low mood has nights to compare), and a pleasant day every
    /// third. Only logs already past `now`.
    static func moods(_ day: Day, back: Int, now: Date, calendar: Calendar) -> [MoodLog] {
        let start = day.start(calendar: calendar)
        var logs: [MoodLog] = []
        if back == 0 {
            logs.append(MoodLog(time: start.addingTimeInterval(8 * 3_600 + 10 * 60), kind: .momentary, valence: 0.48,
                                feeling: .pleasant, labels: ["calm", "content"]))
        }
        if back % 5 == 3 {
            logs.append(MoodLog(time: start.addingTimeInterval(21 * 3_600 + 5 * 60), kind: .daily, valence: -0.46,
                                feeling: .unpleasant, labels: ["stressed", "drained"]))
        } else if back % 3 == 0 {
            logs.append(MoodLog(time: start.addingTimeInterval(21.5 * 3_600), kind: .daily, valence: 0.52,
                                feeling: .pleasant, labels: ["content", "grateful"]))
        }
        return logs.filter { $0.time <= now }
    }

    /// Synthetic mindful minutes: a 10 to 14 minute sit every fourth day, yesterday's among them so
    /// today's card shows Mindful, a one-minute Breathe two days after each (under Mindful's line),
    /// none on the others.
    static func mindfulMinutes(back: Int) -> Double {
        switch back % 4 {
        case 1: Double(10 + 2 * (back % 3))
        case 3: 1
        default: 0
        }
    }

    /// Synthetic heart alerts from Apple Watch: a low heart rate alert at 03:40 last night (below
    /// 40 bpm) so today's Recovery shows its line, and a high one at 14:05 (above 120 bpm) three
    /// days ago; none on the other days. Only alerts already past `now`.
    static func heartAlerts(_ day: Day, back: Int, now: Date, calendar: Calendar) -> [HeartAlert] {
        let start = day.start(calendar: calendar)
        let alerts: [HeartAlert] = switch back {
        case 0: [HeartAlert(kind: .low, time: start.addingTimeInterval(3 * 3_600 + 40 * 60), threshold: 40)]
        case 3: [HeartAlert(kind: .high, time: start.addingTimeInterval(14 * 3_600 + 5 * 60), threshold: 120)]
        default: []
        }
        return alerts.filter { $0.time <= now }
    }
}
