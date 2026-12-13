import SwiftUI

/// Body's blood pressure from a cuff in Apple Health: the 4-week average and its category, the
/// latest reading, and what weight loss did to it in trials.
struct BloodPressurePanel: View {
    let summary: BloodPressure.Summary

    var body: some View {
        Panel("Blood pressure", trailing: summary.latest.source, footer: Self.footer) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.headline(summary)).font(Theme.font(15)).foregroundStyle(Theme.text)
                Text(Self.latest(summary)).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    static let footer = "Home readings averaged, in the American Heart Association's categories; a diagnosis needs a clinician. "
        + "In a review of 25 trials, each kg lost lowered the top number by about 1 mmHg."

    /// "Average 124/78 over 9 readings in 4 weeks: elevated."
    static func headline(_ summary: BloodPressure.Summary) -> String {
        let reading = "\(Format.number(summary.systolic))/\(Format.number(summary.diastolic))"
        let count = summary.count == 1 ? "1 reading" : "\(summary.count) readings"
        guard let category = summary.category else { return "\(reading) from \(count); a category needs readings on 2 days." }
        return "Average \(reading) over \(count) in 4 weeks: \(category.name)."
    }

    /// "Latest 121/77 mmHg, Dec 12."
    static func latest(_ summary: BloodPressure.Summary, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let latest = summary.latest
        return "Latest \(Format.number(latest.systolic))/\(Format.number(latest.diastolic)) mmHg, "
            + "\(Format.shortDate(Day(latest.measuredAt, calendar: calendar), calendar: calendar, locale: locale))."
    }
}
