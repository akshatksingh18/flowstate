import Charts
import SwiftUI

/// One bar a day, coloured per bar.
struct DailyBarChart: View {
    struct Bar: Identifiable {
        let id: String
        let label: String
        let value: Double
        let color: Color
        /// What the bubble names when the axis label is too short ("June" for "J").
        var when: String? = nil
    }

    let bars: [Bar]
    var maximum: Double?
    /// Show every bar's label (a week) rather than a few dates.
    var labelEvery = 1
    /// Decimals in the bubble a finger brings up.
    var digits = 0

    @State private var chosen: String?
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let picked = bars.first { $0.id == chosen && $0.value > 0 }
        let labelled = Set(sparseIndices(bars.count, every: labelEvery).map { bars[$0].id })
        Chart {
            ForEach(bars) { bar in
                BarMark(x: .value("Day", bar.id), y: .value("Value", grown || reduceMotion ? bar.value : 0), width: .ratio(0.7))
                    .cornerRadius(2)
                    .foregroundStyle(bar.color.opacity(picked == nil || picked?.id == bar.id ? 1 : 0.45))
                    .accessibilityLabel(bar.label)
            }
            if let picked {
                readingRule(x: picked.id, ChartBubble(value: Format.number(picked.value, digits: digits), when: picked.when ?? picked.label))
            }
        }
        .chartXSelection(value: $chosen)
        .sensoryFeedback(.selection, trigger: picked?.id)
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { grown = true } }
        .chartYScale(domain: 0...(maximum ?? max(1, bars.map(\.value).max() ?? 1)))
        .chartXScale(range: .plotDimension(endPadding: labelEvery > 1 ? lastLabelRoom : 0))
        .chartXAxis {
            // A category axis can mark every bar whatever `values` says, so the label checks too, or
            // 30 dates run together. Fixed size, or the first and last are cut to the room by their bar.
            AxisMarks(values: bars.filter { labelled.contains($0.id) }.map(\.id)) { value in
                AxisValueLabel(collisionResolution: .disabled) {
                    if let id = value.as(String.self), labelled.contains(id), let bar = bars.first(where: { $0.id == id }) {
                        Text(bar.label).font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                    }
                }
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 120)
        .dynamicTypeSize(...TextSize.largestInCharts)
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
                    Text(items[index].1).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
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
