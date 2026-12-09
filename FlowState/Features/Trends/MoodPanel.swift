import Charts
import SwiftUI

/// How you felt over 30 days: a dot a logged day from unpleasant to pleasant, the days that set Low
/// mood in the accent; a finger reads a day's feeling and words.
struct MoodPanel: View {
    let moods: MoodDays

    @State private var chosen: Date?

    static let footer = "From State of Mind in Apple Health, the day's mood or else its latest moment. Days without a log are left out. "
        + "Context beside your scores, never part of them."

    var body: some View {
        let calendar = Calendar.current
        let picked = chosen.flatMap { date in
            ChartReading.nearest(moods.points, to: date.timeIntervalSinceReferenceDate) {
                $0.day.start(calendar: calendar).timeIntervalSinceReferenceDate
            }
        }.map { moods.points[$0] }
        Panel("How you felt", trailing: "\(MoodDays.days) days", footer: Self.footer) {
            VStack(alignment: .leading, spacing: 10) {
                Text(moods.headline).font(Theme.font(17, weight: .semibold))
                Chart {
                    RuleMark(y: .value("Neutral", MoodLog.Feeling.neutral.rawValue))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(Theme.line)
                    ForEach(moods.points, id: \.day) { point in
                        PointMark(x: .value("Day", point.day.start(calendar: calendar), unit: .day),
                                  y: .value("Feeling", point.feeling.rawValue))
                            .symbolSize(point.isLow ? 55 : 40)
                            .foregroundStyle(point.isLow ? Theme.accent : Theme.text2)
                    }
                    if let picked {
                        readingRule(x: picked.day.start(calendar: calendar),
                                    ChartBubble(value: picked.feeling.words, when: Format.dayTitle(picked.day, today: moods.today)))
                    }
                }
                .chartXSelection(value: $chosen)
                .sensoryFeedback(.selection, trigger: picked?.day)
                .chartXScale(domain: moods.first.start(calendar: calendar)...moods.today.adding(days: 1, calendar: calendar).start(calendar: calendar))
                .chartYScale(domain: 1...7)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [1, 4, 7]) { value in
                        AxisGridLine().foregroundStyle(Theme.line)
                        AxisValueLabel {
                            if let step = value.as(Int.self) {
                                Text(step == 7 ? "Pleasant" : step == 1 ? "Unpleasant" : "Neutral")
                                    .font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { value in
                        AxisValueLabel(collisionResolution: .disabled) {
                            if let date = value.as(Date.self) {
                                Text(Format.shortDate(Day(date, calendar: calendar), calendar: calendar))
                                    .font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                            }
                        }
                    }
                }
                .frame(height: 130)
                .dynamicTypeSize(...TextSize.largestInCharts)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("How you felt over \(MoodDays.days) days: \(moods.headline). "
                    + "\(moods.lowDays) day\(moods.lowDays == 1 ? "" : "s") slightly unpleasant or below.")
                HStack(spacing: 14) {
                    legend(Theme.text2, "Day's mood")
                    legend(Theme.accent, "Slightly unpleasant or below")
                }
                .font(Theme.font(12)).foregroundStyle(Theme.text2)
                if let picked, !picked.labels.isEmpty {
                    Text(MoodDays.words(picked)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
            }
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(text)
        }
    }
}
