import Foundation

/// The average day's Strain over each of the last 8 seven-day spans, ending yesterday, against the
/// 4 spans before the last. Context, not a risk zone: a week's load against the month before
/// doesn't predict injury reliably (Impellizzeri 2020). Pure.
struct StrainWeeks: Equatable {
    struct Span: Equatable {
        /// The span's last day.
        let end: Day
        /// The average scored day's Strain.
        let average: Double
    }

    static let count = 8
    static let compared = 4
    /// Scored days a span needs before its average is shown.
    static let minimumDays = 5

    /// Oldest first; a span with too few scored days is left out. The last is the latest 7 days.
    let spans: [Span]
    /// The lowest and highest of the compared spans; nil with fewer than 2 of them.
    let usual: ClosedRange<Double>?

    var latest: Span? { spans.last }

    /// "9.7 a day, above your usual 8.1–9.0".
    func headline(locale: Locale = .current) -> String {
        guard let latest else { return "" }
        let value = Format.number(latest.average, digits: 1, locale: locale)
        guard let usual else { return "\(value) a day over the last 7 days" }
        let range = "\(Format.number(usual.lowerBound, digits: 1, locale: locale))–\(Format.number(usual.upperBound, digits: 1, locale: locale))"
        let low = (usual.lowerBound * 10).rounded() / 10, high = (usual.upperBound * 10).rounded() / 10
        let shown = (latest.average * 10).rounded() / 10
        if shown > high { return "\(value) a day, above your usual \(range)" }
        if shown < low { return "\(value) a day, below your usual \(range)" }
        return "\(value) a day, in your usual \(range)"
    }

    /// Nil unless the latest 7 days have enough scored days.
    static func make(today: Day, calendar: Calendar = .current, strain: (Day) -> Double?) -> StrainWeeks? {
        let yesterday = today.adding(days: -1, calendar: calendar)
        let spans = (0..<count).reversed().compactMap { back -> Span? in
            let end = yesterday.adding(days: -7 * back, calendar: calendar)
            let values = (0..<7).compactMap { strain(end.adding(days: -$0, calendar: calendar)) }
            guard values.count >= minimumDays, let average = Statistics.mean(values) else { return nil }
            return Span(end: end, average: average)
        }
        guard let last = spans.last, last.end == yesterday else { return nil }
        let first = yesterday.adding(days: -7 * compared, calendar: calendar)
        let earlier = spans.dropLast().filter { $0.end >= first }.map(\.average)
        let usual = earlier.count >= 2 ? (earlier.min() ?? 0)...(earlier.max() ?? 0) : nil
        return StrainWeeks(spans: spans, usual: usual)
    }
}
