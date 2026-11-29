import Foundation

/// The stored days a score reads, by day. Scores look back from a day, never forward.
struct ScoreHistory {
    /// The longest window any score reads (Strain's 180-day maximum heart rate) plus the day itself.
    static let span = 181

    let calendar: Calendar
    private let days: [Day: DailyInputs]

    init(_ inputs: [DailyInputs], calendar: Calendar = .current) {
        self.calendar = calendar
        days = Dictionary(inputs.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
    }

    subscript(day: Day) -> DailyInputs? { days[day] }

    /// The stored days among the `count` days before `day`, newest first.
    func prior(_ count: Int, before day: Day) -> [DailyInputs] {
        guard count > 0 else { return [] }
        return (1...count).compactMap { days[day.adding(days: -$0, calendar: calendar)] }
    }
}
