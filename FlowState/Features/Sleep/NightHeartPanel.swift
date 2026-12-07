import Charts
import SwiftUI

/// The night's heart rate from falling asleep to waking, its lowest point marked and your usual
/// sleeping heart rate as a band; a finger reads any moment.
struct NightHeartPanel: View {
    let heart: NightHeart
    let usual: UsualRange?

    @State private var chosen: Date?

    var body: some View {
        let values = heart.points.map(\.bpm) + (usual.map { [$0.low, $0.high] } ?? [])
        let low = ((values.min() ?? 40) - 3).rounded(.down), high = ((values.max() ?? 80) + 3).rounded(.up)
        let picked = chosen.flatMap { time in
            ChartReading.nearest(heart.points, to: time.timeIntervalSinceReferenceDate) { $0.time.timeIntervalSinceReferenceDate }
        }.map { heart.points[$0] }
        Panel("Heart rate overnight", trailing: usual == nil ? nil : "shaded: your usual",
              footer: "Your heart usually reaches its low in deep sleep. After drinking, sleeping heart rate ran about 3 bpm higher in a smartwatch study; one high night is context, not a verdict.") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Lowest \(Format.number(heart.lowest.bpm)) bpm at \(Format.clock(heart.lowest.time))")
                    .font(Theme.font(17, weight: .semibold))
                Chart {
                    if let usual {
                        RectangleMark(yStart: .value("Usual low", usual.low), yEnd: .value("Usual high", usual.high))
                            .foregroundStyle(Theme.text.opacity(0.07))
                    }
                    ForEach(heart.points, id: \.time) { point in
                        LineMark(x: .value("Time", point.time), y: .value("Heart rate", point.bpm))
                            .interpolationMethod(.monotone)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .foregroundStyle(Theme.heart)
                    }
                    PointMark(x: .value("Time", heart.lowest.time), y: .value("Heart rate", heart.lowest.bpm))
                        .symbolSize(70)
                        .foregroundStyle(Theme.heart)
                    if let picked {
                        readingRule(x: picked.time, ChartBubble(value: Format.number(picked.bpm), unit: "bpm", when: Format.clock(picked.time)))
                    }
                }
                .chartXSelection(value: $chosen)
                .sensoryFeedback(.selection, trigger: picked?.time)
                .chartYScale(domain: low...high)
                .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Theme.line)
                        AxisValueLabel {
                            if let bpm = value.as(Double.self) { Text(Format.number(bpm)).font(.system(size: 11)).foregroundStyle(Theme.text2) }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .hour, count: 2)) { value in
                        AxisGridLine().foregroundStyle(Theme.line)
                        // Fixed size, or a label near the chart's end is cut to "…".
                        AxisValueLabel(collisionResolution: .disabled) {
                            if let time = value.as(Date.self) { Text(Format.clock(time)).font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize() }
                        }
                    }
                }
                .frame(height: 150)
                .dynamicTypeSize(...TextSize.largestInCharts)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heart rate overnight, lowest \(Format.number(heart.lowest.bpm)) beats a minute at \(Format.clock(heart.lowest.time))")
            }
        }
    }
}
