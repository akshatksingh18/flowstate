import Charts
import SwiftUI

/// A line of daily values over the band that is usual for you, broken where days are missing.
/// Drag across it to choose a day.
struct UsualChart: View {
    let values: [DayValue]
    let usual: UsualRange?
    let color: Color
    /// The days the chart spans, also where nothing was measured.
    let first: Day
    let last: Day
    @Binding var selected: Day?
    var height: CGFloat = 170

    private var span: Int {
        Calendar.current.dateComponents([.day], from: first.start(), to: last.start()).day ?? 0
    }

    var body: some View {
        let runs = UsualRange.runs(values)
        let domain = Self.domain(values.map(\.value) + (usual.map { [$0.low, $0.high] } ?? []))
        let showsPoints = span <= 31
        Chart {
            if let usual {
                RectangleMark(xStart: .value("From", first.start()), xEnd: .value("To", last.start()),
                              yStart: .value("Low", usual.low), yEnd: .value("High", usual.high))
                    .foregroundStyle(Color.white.opacity(0.07))
                    .annotation(position: .overlay, alignment: .topTrailing) {
                        Text("your usual").font(.system(size: 11)).foregroundStyle(Theme.text2).padding(4)
                    }
            }
            ForEach(runs.indices, id: \.self) { run in
                ForEach(runs[run], id: \.day) { point in
                    LineMark(x: .value("Day", point.day.start()), y: .value("Value", point.value), series: .value("Run", run))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .foregroundStyle(color)
                }
            }
            ForEach(points(runs, all: showsPoints), id: \.day) { point in
                PointMark(x: .value("Day", point.day.start()), y: .value("Value", point.value))
                    .symbolSize(isOutside(point) ? 34 : 18)
                    .foregroundStyle(isOutside(point) ? Color.white : color)
            }
            if let selected {
                RuleMark(x: .value("Day", selected.start()))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Theme.text2)
                if let point = values.first(where: { $0.day == selected }) {
                    PointMark(x: .value("Day", point.day.start()), y: .value("Value", point.value))
                        .symbolSize(90)
                        .foregroundStyle(color)
                }
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: first.start()...last.start(), range: .plotDimension(startPadding: 4, endPadding: lastLabelRoom))
        .chartXAxis { axis }
        .chartYAxis { valueAxis() }
        .chartXSelection(value: Binding<Date?>(
            get: { selected.map { $0.start() } },
            set: { date in selected = date.map { nearest($0) } }
        ))
        .sensoryFeedback(.selection, trigger: selected)
        .frame(height: height)
    }

    /// Every value on a short chart; on a long one only the days that stand alone.
    private func points(_ runs: [[DayValue]], all: Bool) -> [DayValue] {
        all ? values : runs.filter { $0.count == 1 }.flatMap { $0 }
    }

    private func isOutside(_ point: DayValue) -> Bool {
        usual.map { $0.place(point.value) != .inside } ?? false
    }

    /// The day closest to a touched moment, kept on the chart.
    private func nearest(_ date: Date) -> Day {
        min(last, max(first, Day(date.addingTimeInterval(12 * 3_600))))
    }

    /// Weekdays over a week, weekly dates over a month, months over longer; edge labels stay inside.
    private var axis: some AxisContent {
        let (component, count): (Calendar.Component, Int) = span > 200 ? (.month, 3) : span > 31 ? (.month, 1) : (.day, span < 8 ? 1 : 7)
        let style: Date.FormatStyle = span < 8 ? .dateTime.weekday(.abbreviated)
            : span > 31 ? .dateTime.month(.abbreviated) : .dateTime.month(.abbreviated).day()
        return AxisMarks(preset: .aligned, values: .stride(by: component, count: count)) { _ in
            AxisGridLine().foregroundStyle(Theme.line)
            AxisValueLabel(format: style).foregroundStyle(Theme.text2)
        }
    }

    /// The chart's value range: the values with 15% headroom each side (at least 0.5), never
    /// below zero for values that never are.
    static func domain(_ values: [Double]) -> ClosedRange<Double> {
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let pad = max((high - low) * 0.15, 0.5)
        let floor = low >= 0 ? max(0, low - pad) : low - pad
        return floor...(high + pad)
    }
}

/// The value a chart stands on: its day, the value and where it sits against your usual.
struct ChartHeadline: View {
    let label: String
    /// Nil when that day has no reading.
    let value: String?
    let unit: String
    /// "in your usual 42–55".
    let words: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 12.5)).foregroundStyle(Theme.text2)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if let value {
                    Text(value).font(Theme.number(26, weight: .bold))
                    if !unit.isEmpty { Text(unit).font(.system(size: 13)).foregroundStyle(Theme.text2) }
                    if let words { Text(words).font(.system(size: 13)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8) }
                } else {
                    Text("No reading this day").font(.system(size: 15)).foregroundStyle(Theme.text2).frame(minHeight: 31)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A value's place on its usual range: the grey span is usual, the dot is the value.
struct UsualTrack: View {
    let usual: UsualRange
    let value: Double
    let color: Color

    static let width: CGFloat = 84

    var body: some View {
        let pad = max((usual.high - usual.low) * 0.6, 0.001)
        let low = min(usual.low - pad, value)
        let high = max(usual.high + pad, value)
        let room = Self.width - 10
        let x = { (value: Double) -> CGFloat in 5 + room * CGFloat((value - low) / (high - low)) }
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.track).frame(width: Self.width, height: 4)
            Capsule().fill(Theme.text2.opacity(0.55)).frame(width: max(4, x(usual.high) - x(usual.low)), height: 8).offset(x: x(usual.low))
            Circle().fill(color).frame(width: 10, height: 10).offset(x: x(value) - 5)
        }
        .frame(width: Self.width, height: 20)
        .accessibilityHidden(true)
    }
}
