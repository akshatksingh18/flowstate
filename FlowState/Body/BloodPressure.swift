import Foundation

/// Home blood pressure from a cuff in Apple Health: the average of the last 4 weeks' readings in
/// the AHA/ACC categories, never one reading on its own. Context, not a diagnosis. Pure.
enum BloodPressure {
    /// The AHA/ACC adult categories (2017, kept in the 2025 guideline), by the higher of the two.
    enum Category: Int, Comparable {
        case normal, elevated, stageOne, stageTwo

        var name: String {
            switch self {
            case .normal: "normal"
            case .elevated: "elevated"
            case .stageOne: "stage 1 high"
            case .stageTwo: "stage 2 high"
            }
        }

        static func < (lhs: Category, rhs: Category) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    struct Summary: Equatable {
        let latest: BloodPressureReading
        /// mmHg, the means over the window.
        let systolic: Double
        let diastolic: Double
        let count: Int
        /// nil until readings on 2 days: the guideline averages readings on separate occasions.
        let category: Category?
    }

    /// Days looked back over, today included.
    static let window = 28
    static let minimumDays = 2
    /// Systolic mmHg lower per kg lost, in a review of 25 trials (Neter 2003).
    static let perKilogram = 1.05

    static func category(systolic: Double, diastolic: Double) -> Category {
        let bySystolic: Category = systolic >= 140 ? .stageTwo : systolic >= 130 ? .stageOne : systolic >= 120 ? .elevated : .normal
        let byDiastolic: Category = diastolic >= 90 ? .stageTwo : diastolic >= 80 ? .stageOne : .normal
        return max(bySystolic, byDiastolic)
    }

    /// The last 4 weeks' readings; nil without one.
    static func summary(_ readings: [BloodPressureReading], today: Day, calendar: Calendar = .current) -> Summary? {
        let start = today.adding(days: -(window - 1), calendar: calendar).start(calendar: calendar)
        let end = today.adding(days: 1, calendar: calendar).start(calendar: calendar)
        let recent = readings.filter { $0.measuredAt >= start && $0.measuredAt < end }.sorted { $0.measuredAt < $1.measuredAt }
        guard let latest = recent.last, let systolic = Statistics.mean(recent.map(\.systolic)),
              let diastolic = Statistics.mean(recent.map(\.diastolic)) else { return nil }
        let days = Set(recent.map { Day($0.measuredAt, calendar: calendar) }).count
        return Summary(latest: latest, systolic: systolic, diastolic: diastolic, count: recent.count,
                       category: days >= minimumDays ? category(systolic: systolic, diastolic: diastolic) : nil)
    }
}
