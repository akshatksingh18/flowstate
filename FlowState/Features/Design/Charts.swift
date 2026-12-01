import Charts
import SwiftUI

/// A line of nightly values over the shaded normal range, with each night as a dot.
struct NightlyLineChart: View {
    let values: [DayValue]
    let mean: [DayValue]
    let range: ClosedRange<Double>?
    let color: Color
    var unit = ""

    var body: some View {
        let calendar = Calendar.current
        Chart {
            if let range, let first = values.first?.day, let last = values.last?.day {
                RectangleMark(
                    xStart: .value("From", first.start(calendar: calendar)),
                    xEnd: .value("To", last.start(calendar: calendar)),
                    yStart: .value("Low", range.lowerBound),
                    yEnd: .value("High", range.upperBound)
                )
                .foregroundStyle(color.opacity(0.15))
            }
            ForEach(values, id: \.day) { point in
                PointMark(x: .value("Night", point.day.start(calendar: calendar)), y: .value("Value", point.value))
                    .symbolSize(14)
                    .foregroundStyle(Theme.text2.opacity(0.55))
            }
            ForEach(mean, id: \.day) { point in
                LineMark(x: .value("Night", point.day.start(calendar: calendar)), y: .value("Mean", point.value))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .foregroundStyle(color)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis { dayAxis() }
        .chartYAxis { valueAxis() }
        .frame(height: 150)
    }
}

/// One bar a day, coloured per bar.
struct DailyBarChart: View {
    struct Bar: Identifiable {
        let id: String
        let label: String
        let value: Double
        let color: Color
    }

    let bars: [Bar]
    var maximum: Double?
    /// Show every bar's label (a week) rather than a few dates.
    var labelEvery = 1

    var body: some View {
        Chart(bars) { bar in
            BarMark(x: .value("Day", bar.id), y: .value("Value", bar.value), width: .ratio(0.7))
                .cornerRadius(2)
                .foregroundStyle(bar.color)
                .accessibilityLabel(bar.label)
        }
        .chartYScale(domain: 0...(maximum ?? max(1, bars.map(\.value).max() ?? 1)))
        .chartXScale(range: .plotDimension(endPadding: labelEvery > 1 ? lastLabelRoom : 0))
        .chartXAxis {
            AxisMarks(values: sparseIndices(bars.count, every: labelEvery).map { bars[$0].id }) { value in
                // Fixed size, or the first and last labels are cut to the room beside their bar.
                AxisValueLabel(collisionResolution: .disabled) {
                    if let id = value.as(String.self), let bar = bars.first(where: { $0.id == id }) {
                        Text(bar.label).font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                    }
                }
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 120)
    }
}

/// A proportion bar of parts, with a legend underneath.
struct ProportionBar: View {
    struct Part: Identifiable {
        var id: String { name }
        let name: String
        let value: Double
        let color: Color
        let detail: String
    }

    let parts: [Part]

    var body: some View {
        // Empty parts stay in the legend but draw nothing.
        let drawn = parts.filter { $0.value > 0 }
        let total = max(1, drawn.reduce(0) { $0 + $1.value })
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(drawn) { part in
                        RoundedRectangle(cornerRadius: 3).fill(part.color)
                            .frame(width: max(2, (geometry.size.width - CGFloat(drawn.count - 1) * 2) * part.value / total))
                    }
                }
            }
            .frame(height: 18)
            FlowLegend(items: parts.map { ($0.color, "\($0.name) \($0.detail)") })
        }
        .accessibilityElement(children: .combine)
    }
}

struct FlowLegend: View {
    let items: [(Color, String)]

    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 120), alignment: .leading)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 6) {
                    Circle().fill(items[index].0).frame(width: 8, height: 8)
                    Text(items[index].1).font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                }
            }
        }
    }
}

/// Every `every`th index and the last, leaving out one too close to the last to fit its label.
func sparseIndices(_ count: Int, every: Int) -> [Int] {
    guard count > 0 else { return [] }
    let step = max(1, every)
    return stride(from: 0, to: count - 1, by: step).filter { count - 1 - $0 >= (step + 1) / 2 } + [count - 1]
}

/// Plot width kept free after the last day, so a date label centred under it stays in the panel.
let lastLabelRoom: CGFloat = 12

func dayAxis() -> some AxisContent {
    AxisMarks(preset: .aligned, values: .stride(by: .day, count: 7)) { _ in
        AxisGridLine().foregroundStyle(Theme.line)
        AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(Theme.text2)
    }
}

func valueAxis() -> some AxisContent {
    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
        AxisGridLine().foregroundStyle(Theme.line)
        AxisValueLabel().foregroundStyle(Theme.text2)
    }
}
