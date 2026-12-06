import Foundation

/// Where your own values usually sit: the middle of the 60 days before a day, one spread either
/// side, about two days in three. Pure.
struct UsualRange: Equatable {
    enum Place: Equatable {
        case below, inside, above
    }

    static let days = 60
    static let minimumCount = 14

    let low: Double
    let high: Double

    /// Nil with fewer than `minimumCount` days before `day`, or when they never change.
    /// `logarithmic` values (HRV) are compared on their log scale.
    static func make(_ values: [DayValue], before day: Day, logarithmic: Bool = false, calendar: Calendar = .current) -> UsualRange? {
        let first = day.adding(days: -days, calendar: calendar)
        let past = values.filter { $0.day >= first && $0.day < day }.map(\.value)
        if logarithmic {
            guard let baseline = Baseline.make(past.filter { $0 > 0 }.map { log($0) }, minimumCount: minimumCount), baseline.spread > 0 else { return nil }
            return UsualRange(low: exp(baseline.center - baseline.spread), high: exp(baseline.center + baseline.spread))
        }
        guard let baseline = Baseline.make(past, minimumCount: minimumCount), baseline.spread > 0 else { return nil }
        let low = baseline.center - baseline.spread
        return UsualRange(low: past.contains { $0 < 0 } ? low : max(0, low), high: baseline.center + baseline.spread)
    }

    func place(_ value: Double) -> Place {
        value < low ? .below : value > high ? .above : .inside
    }

    /// "in your usual", "below your usual".
    static func words(_ place: Place) -> String {
        switch place {
        case .below: "below your usual"
        case .inside: "in your usual"
        case .above: "above your usual"
        }
    }

    /// "In your usual", "Above your usual", to lead a range: "In your usual 92–95".
    static func sentence(_ place: Place) -> String {
        let text = words(place)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Values split where a day is missing, so a chart's line breaks there.
    static func runs(_ values: [DayValue], calendar: Calendar = .current) -> [[DayValue]] {
        var runs: [[DayValue]] = []
        for value in values {
            if let last = runs.last?.last, last.day.adding(days: 1, calendar: calendar) == value.day {
                runs[runs.count - 1].append(value)
            } else {
                runs.append([value])
            }
        }
        return runs
    }
}
