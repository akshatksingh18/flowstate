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
}
