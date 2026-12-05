import Charts
import SwiftUI

/// Seven days of one score: the line over your usual band with a soft fill, the last day marked and
/// weekdays centred under their days, the last one always shown. A missing day breaks the line. The row or card around it says the value.
struct WeekChart: View {
    let values: [DayValue]
    let usual: UsualRange?
    let color: Color
    let first: Day
    let last: Day
    var height: CGFloat = 120

    var body: some View {
        let runs = UsualRange.runs(values)
        let domain = UsualChart.domain(values.map(\.value) + (usual.map { [$0.low, $0.high] } ?? []))
        let end = values.last.flatMap { $0.day == last ? $0 : nil }
        Chart {
            if let usual {
                RectangleMark(xStart: .value("From", first.start()), xEnd: .value("To", last.start()),
                              yStart: .value("Low", usual.low), yEnd: .value("High", usual.high))
                    .foregroundStyle(Theme.usualBand)
            }
            ForEach(runs.indices, id: \.self) { run in
                ForEach(runs[run], id: \.day) { point in
                    AreaMark(x: .value("Day", point.day.start()), yStart: .value("Floor", domain.lowerBound),
                             yEnd: .value("Value", point.value), series: .value("Run", run))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(colors: [color.opacity(0.26), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Day", point.day.start()), y: .value("Value", point.value), series: .value("Run", run))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(color)
                }
            }
            if let end {
                RuleMark(x: .value("Day", last.start()))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .foregroundStyle(color.opacity(0.45))
                PointMark(x: .value("Day", end.day.start()), y: .value("Value", end.value))
                    .symbolSize(54)
                    .foregroundStyle(color)
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: first.start()...last.start(), range: .plotDimension(padding: 10))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { value in
                AxisValueLabel(anchor: .top, collisionResolution: .disabled) {
                    if let date = value.as(Date.self) {
                        let isLast = Day(date) == last
                        Text(date, format: .dateTime.weekday(.narrow))
                            .font(Theme.fixedNumber(11, weight: isLast ? .semibold : .regular))
                            .foregroundStyle(isLast ? Theme.text : Theme.text2)
                    }
                }
            }
        }
        .chartPlotStyle { $0.clipped() }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A small week line beside a row's value: your usual band behind, the last day marked.
struct WeekSpark: View {
    let values: [DayValue]
    let usual: UsualRange?
    let color: Color
    let first: Day
    let last: Day
    var width: CGFloat = 120
    var height: CGFloat = 40

    var body: some View {
        let runs = UsualRange.runs(values)
        let domain = UsualChart.domain(values.map(\.value) + (usual.map { [$0.low, $0.high] } ?? []))
        let end = values.last.flatMap { $0.day == last ? $0 : nil }
        Chart {
            if let usual {
                RectangleMark(xStart: .value("From", first.start()), xEnd: .value("To", last.start()),
                              yStart: .value("Low", usual.low), yEnd: .value("High", usual.high))
                    .foregroundStyle(Theme.usualBand)
            }
            ForEach(runs.indices, id: \.self) { run in
                ForEach(runs[run], id: \.day) { point in
                    LineMark(x: .value("Day", point.day.start()), y: .value("Value", point.value), series: .value("Run", run))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(color)
                }
            }
            if let end {
                PointMark(x: .value("Day", end.day.start()), y: .value("Value", end.value))
                    .symbolSize(30)
                    .foregroundStyle(color)
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: first.start()...last.start(), range: .plotDimension(padding: 4))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
