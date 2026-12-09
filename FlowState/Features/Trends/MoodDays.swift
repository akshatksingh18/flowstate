import Foundation

/// The last 30 days' moods from State of Mind in Apple Health: each day's deciding log (its daily mood,
/// else its latest moment), the same one Low mood reads. Read only; nothing is inferred and no score
/// uses it. Pure.
struct MoodDays: Equatable {
    static let days = 30

    struct Point: Equatable {
        let day: Day
        let feeling: MoodLog.Feeling
        /// Up to three of its words.
        let labels: [String]

        /// Slightly unpleasant or worse, so the night after has Low mood.
        var isLow: Bool { feeling <= .slightlyUnpleasant }
    }

    let first: Day
    let today: Day
    /// Oldest first; days without a log are left out.
    let points: [Point]

    /// nil without a log in the 30 days ending on `today`.
    static func make(history: ScoreHistory, today: Day, days: Int = MoodDays.days) -> MoodDays? {
        let first = today.adding(days: -(days - 1), calendar: history.calendar)
        let points = (0..<days).compactMap { offset -> Point? in
            let day = first.adding(days: offset, calendar: history.calendar)
            guard let log = history[day]?.moods.flatMap(MoodLog.deciding) else { return nil }
            return Point(day: day, feeling: log.feeling, labels: Array(log.labels.prefix(3)))
        }
        return points.isEmpty ? nil : MoodDays(first: first, today: today, points: points)
    }

    /// The middle day's feeling, the lower of two middles.
    var middle: MoodLog.Feeling? {
        let sorted = points.map(\.feeling).sorted()
        return sorted.isEmpty ? nil : sorted[(sorted.count - 1) / 2]
    }

    var lowDays: Int { points.filter(\.isLow).count }

    /// "Usually pleasant · 21 of 30 days logged".
    var headline: String {
        let logged = "\(points.count) of \(Self.days) day\(points.count == 1 ? "" : "s") logged"
        guard let middle else { return logged }
        return "Usually \(middle.words.lowercased()) · \(logged)"
    }

    /// "Pleasant · calm, content", for the reading bubble and VoiceOver.
    static func words(_ point: Point) -> String {
        point.labels.isEmpty ? point.feeling.words : "\(point.feeling.words) · \(point.labels.joined(separator: ", "))"
    }
}
