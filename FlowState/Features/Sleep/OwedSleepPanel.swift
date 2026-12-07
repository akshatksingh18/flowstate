import Charts
import SwiftUI

/// Where tonight's owed sleep comes from: a bar a night for the nights the debt is counted over,
/// each night's sleep against your target. Short nights fall below the line in the sleep colour;
/// long ones rise above it, muted, since they don't pay the debt back. A finger reads a night.
struct OwedSleepPanel: View {
    let nights: [SleepModel.OwedNight]
    let need: SleepScore.Need

    @State private var chosen: String?

    var body: some View {
        let hours = nights.map { $0.difference / 3600 }
        let reach = max(1, (hours.map(abs).max() ?? 1).rounded(.up))
        let picked = nights.first { $0.day.key == chosen }
        Panel("Where it comes from", trailing: "\(SleepScore.debtNights) nights",
              footer: "Each bar is a night's sleep against your \(Format.shortDuration(need.target)) target. Short nights add up, and a quarter of their total is added tonight; a long night doesn't pay them back, and each drops out after \(SleepScore.debtNights) nights.") {
            VStack(alignment: .leading, spacing: 10) {
                Text(SleepModel.owedHeadline(nights) + (need.debt < 60 ? "" : " · \(Format.shortDuration(need.debt)) in all"))
                    .font(Theme.font(17, weight: .semibold))
                Chart {
                    RuleMark(y: .value("Target", 0)).foregroundStyle(Theme.text2.opacity(0.5))
                    ForEach(nights, id: \.day) { night in
                        BarMark(x: .value("Night", night.day.key), y: .value("Against target", night.difference / 3600), width: .ratio(0.6))
                            .cornerRadius(2)
                            .foregroundStyle((night.difference < 0 ? Theme.sleep : Theme.text2.opacity(0.45))
                                .opacity(picked == nil || picked?.day == night.day ? 1 : 0.45))
                            .accessibilityLabel(Format.weekday(night.day))
                            .accessibilityValue("\(Format.hoursMinutes(night.asleep)) asleep, \(Format.signedDuration(night.difference))")
                    }
                    if let picked {
                        readingRule(x: picked.day.key, ChartBubble(value: Format.signedDuration(picked.difference),
                                                                   when: "\(Format.weekday(picked.day)) · \(Format.hoursMinutes(picked.asleep))"))
                    }
                }
                .chartXSelection(value: $chosen)
                .sensoryFeedback(.selection, trigger: picked?.day)
                .chartYScale(domain: -reach...reach)
                .chartXAxis {
                    AxisMarks(values: nights.map(\.day.key)) { value in
                        AxisValueLabel(collisionResolution: .disabled) {
                            if let key = value.as(String.self), let night = nights.first(where: { $0.day.key == key }) {
                                Text(Format.weekday(night.day)).font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: [-reach, 0, reach]) { value in
                        AxisGridLine().foregroundStyle(Theme.line)
                        AxisValueLabel {
                            if let hours = value.as(Double.self) {
                                Text(hours == 0 ? "0" : (hours > 0 ? "+" : Format.minus) + Format.shortDuration(abs(hours) * 3600)).font(.system(size: 11)).foregroundStyle(Theme.text2)
                            }
                        }
                    }
                }
                .frame(height: 140)
                .dynamicTypeSize(...TextSize.largestInCharts)
            }
        }
    }
}
