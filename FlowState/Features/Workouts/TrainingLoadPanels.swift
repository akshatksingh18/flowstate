import Charts
import SwiftUI

/// This week's exercise minutes by day against an even pace to WHO's 150, lift days marked.
struct ActivityWeekPanel: View {
    let week: ActivityWeek

    var body: some View {
        Panel("This week", footer: footer) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Format.number(week.total)).font(Theme.number(30, weight: .medium))
                    Text("of \(Format.number(ActivityWeek.target)) exercise minutes").font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                .accessibilityElement(children: .combine)
                chart
            }
        }
    }

    private var footer: String {
        let strength = "Strength: \(week.strengthDays) of \(ActivityWeek.strengthTarget) days."
        if week.isMet { return strength + " The week has met WHO's advice." }
        let left = max(0, ActivityWeek.target - week.total)
        return strength + (left > 0 ? " \(Format.number(left)) minutes more reach WHO's 150." : "") + " Minutes are brisk walking or harder."
    }

    private var chart: some View {
        let pace = ActivityWeek.target / 7
        let top = max(pace * 1.6, (week.days.compactMap(\.minutes).max() ?? 0) * 1.15)
        return Chart {
            ForEach(week.days, id: \.day) { day in
                BarMark(x: .value("Day", Format.weekday(day.day)), y: .value("Minutes", day.minutes ?? 0), width: .fixed(18))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(day.minutes == nil ? Theme.track : Theme.strain)
                if day.isStrength {
                    PointMark(x: .value("Day", Format.weekday(day.day)), y: .value("Lift", -top * 0.12))
                        .symbolSize(30)
                        .foregroundStyle(Theme.accent)
                }
            }
            RuleMark(y: .value("Even pace", pace))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Theme.text2)
        }
        .chartYScale(domain: -top * 0.2...top)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().font(.system(size: 11)).foregroundStyle(Theme.text2) }
        }
        .frame(height: 120)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        week.days.filter { $0.minutes != nil }
            .map { "\(Format.weekday($0.day)) \(Format.number($0.minutes ?? 0)) minutes\($0.isStrength ? ", lifted" : "")" }
            .joined(separator: "; ")
    }
}

/// The next run's limit: the longest of the last 30 days plus 10%, over those runs.
struct RunLimitPanel: View {
    let longest: RunJump.Longest
    let runs: [WorkoutsModel.Bests.Run]
    let units: Units

    var body: some View {
        Panel("Next run", footer: "Runs 10–30% past your longest of the last \(RunJump.days) days came with 1.64 times the injury rate in 5,205 runners.") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Up to \(units.distanceText(longest.limit, digits: 1)) \(units.distanceName)").font(Theme.number(22, weight: .semibold))
                    Text("Longest lately \(units.distanceText(longest.metres, digits: 1)) \(units.distanceName), \(Format.shortDate(longest.day))")
                        .font(Theme.font(13)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                if runs.count >= 2 { chart }
            }
        }
    }

    private var chart: some View {
        let limit = longest.limit / units.distance.metres
        return Chart {
            ForEach(runs.indices, id: \.self) { index in
                let run = runs[index]
                BarMark(x: .value("Run", index), y: .value("Distance", run.metres / units.distance.metres), width: .fixed(14))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .foregroundStyle(run.metres == longest.metres ? Theme.text : Theme.quiet.opacity(0.55))
            }
            RuleMark(y: .value("Limit", limit))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Theme.strain)
        }
        .chartYScale(domain: 0...(limit * 1.12))
        .chartXScale(domain: -1...runs.count)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 90)
        .accessibilityHidden(true)
    }
}
