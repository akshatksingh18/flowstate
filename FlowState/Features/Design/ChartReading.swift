import Charts
import SwiftUI

/// What a finger is on in a chart: the value and its unit, then when. Shown in a bubble over a
/// thin rule while dragging; letting go leaves it until the next touch.
struct ChartBubble: View {
    let value: String
    var unit = ""
    let when: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(Theme.fixedNumber(15, weight: .semibold))
            if !unit.isEmpty { Text(unit).font(.system(size: 12)).foregroundStyle(Theme.text2) }
            Text("· \(when)").font(.system(size: 12)).foregroundStyle(Theme.text2)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Theme.track).overlay(Capsule().stroke(Theme.edge)))
        .pageInk()
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// The rule and bubble at a chosen place along x, kept inside the chart's width.
func readingRule<X: Plottable>(x: X, _ bubble: ChartBubble) -> some ChartContent {
    RuleMark(x: .value("Chosen", x))
        .lineStyle(StrokeStyle(lineWidth: 1))
        .foregroundStyle(Theme.text2.opacity(0.7))
        .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) { bubble }
}

/// The same along y, for charts whose rows are the days (Sleep times).
func readingRule<Y: Plottable>(y: Y, _ bubble: ChartBubble) -> some ChartContent {
    RuleMark(y: .value("Chosen", y))
        .lineStyle(StrokeStyle(lineWidth: 0))
        .foregroundStyle(.clear)
        .annotation(position: .top, alignment: .center, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { bubble }
}

enum ChartReading {
    /// The index of the value nearest `target`; nil for no values.
    static func nearest<T>(_ values: [T], to target: Double, by position: (T) -> Double) -> Int? {
        values.indices.min { abs(position(values[$0]) - target) < abs(position(values[$1]) - target) }
    }
}
