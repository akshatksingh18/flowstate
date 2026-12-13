import Foundation

/// Body fat as a direction only. A smart scale can miss fat mass by 2–4 kg against DXA, so the
/// app compares the averages at the start and the end of the last 12 weeks, never one reading.
enum BodyFat {
    struct Trend: Equatable {
        /// Percent, the average of the first readings.
        let from: Double
        /// Percent, the average of the last readings.
        let to: Double
        let weeks: Int
        /// The app that wrote the newest reading.
        let source: String
    }

    /// Days looked back over, today included.
    static let window = 84
    static let minimumReadings = 4
    static let minimumDays = 21.0
    /// Days averaged at each end, or a third of the span when that is shorter.
    static let ends = 14.0
    /// A change under this many points is level.
    static let level = 0.5

    /// The trend over the last 12 weeks; nil with fewer than 4 readings or under 3 weeks apart.
    static func trend(_ readings: [BodyFatReading], today: Day, calendar: Calendar = .current) -> Trend? {
        let start = today.adding(days: -(window - 1), calendar: calendar).start(calendar: calendar)
        let end = today.adding(days: 1, calendar: calendar).start(calendar: calendar)
        let recent = readings.filter { $0.measuredAt >= start && $0.measuredAt < end }.sorted { $0.measuredAt < $1.measuredAt }
        guard recent.count >= minimumReadings, let first = recent.first, let last = recent.last else { return nil }
        let days = last.measuredAt.timeIntervalSince(first.measuredAt) / 86_400
        guard days >= minimumDays else { return nil }
        let edge = min(ends, days / 3) * 86_400
        let early = recent.filter { $0.measuredAt < first.measuredAt.addingTimeInterval(edge) }
        let late = recent.filter { $0.measuredAt > last.measuredAt.addingTimeInterval(-edge) }
        return Trend(from: mean(early), to: mean(late), weeks: Int((days / 7).rounded()), source: last.source)
    }

    private static func mean(_ readings: [BodyFatReading]) -> Double {
        readings.map(\.percent).reduce(0, +) / Double(max(readings.count, 1))
    }
}
