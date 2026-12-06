import Foundation

/// The stored days a score reads, by day. Scores look back from a day, never forward.
struct ScoreHistory {
    /// The longest window any score reads (Strain's 180-day maximum heart rate) plus the day itself.
    static let span = 181

    let calendar: Calendar
    private let days: [Day: DailyInputs]
    /// Each day's middle waking heart rates, sorted once when first asked for: Strain reads every
    /// day's for each of the 30 days after it. One history is built and read by one task.
    private let middles = Middles()

    private final class Middles {
        var byDay: [Day: (low: Double, high: Double)?] = [:]
    }

    init(_ inputs: [DailyInputs], calendar: Calendar = .current) {
        self.calendar = calendar
        days = Dictionary(inputs.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
    }

    subscript(day: Day) -> DailyInputs? { days[day] }

    /// The day's two middle waking heart rates (the same one twice for an odd count), whose mean
    /// is the median; nil without a stored day or with no waking minutes.
    func wakingMiddle(_ day: Day) -> (low: Double, high: Double)? {
        if let known = middles.byDay[day] { return known }
        let sorted = (days[day]?.wakingHeartRate ?? []).map(\.bpm).sorted()
        let middle = sorted.count / 2
        let found: (low: Double, high: Double)? = sorted.isEmpty ? nil
            : (sorted[sorted.count.isMultiple(of: 2) ? middle - 1 : middle], sorted[middle])
        middles.byDay[day] = .some(found)
        return found
    }

    /// The stored days among the `count` days before `day`, newest first.
    func prior(_ count: Int, before day: Day) -> [DailyInputs] {
        guard count > 0 else { return [] }
        return (1...count).compactMap { days[day.adding(days: -$0, calendar: calendar)] }
    }
}
