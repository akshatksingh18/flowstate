import Charts
import SwiftUI

/// Cardio fitness, heart-rate recovery and walking heart rate from the Watch, read from Apple Health when the page opens:
/// each one's trend in words and its year as a chart. Opens from Workouts.
struct FitnessView: View {
    let data: ScreenData
    let profile: Profile

    @State private var model: FitnessModel?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model {
                    card(model.vo2Max, color: Theme.strain)
                    card(model.recovery, color: Theme.heart)
                    card(model.walking, color: Theme.heart)
                    HowLink(how: .fitness())
                } else if let error {
                    Text(error).font(.caption).foregroundStyle(Theme.red)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
            // An error alone is narrower than the page, which would shrink the scroll view to it.
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Fitness")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let now = DemoMode.now
            do {
                let readings = try await DemoMode.isOn ? DemoData.fitness(now: now)
                    : FitnessReader.read(since: now.addingTimeInterval(-365 * 86_400))
                model = FitnessModel.make(readings, now: now, profile: profile)
            } catch {
                self.error = "Fitness couldn't be read from Health: \(HealthProblem.words(error))"
            }
        }
    }

    /// Above this many readings, the line follows the weekly medians.
    static let dotsAbove = 40

    private func card(_ card: FitnessModel.Card, color: Color) -> some View {
        Panel(card.title, trailing: card.reference.map { "shaded: \($0.group)" }, footer: card.detail) {
            Text(card.headline).font(Theme.font(17, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            if card.points.count >= 2 { FitnessChart(card: card, color: color) }
        }
    }
}

/// A year of one Fitness reading; a finger on it reads the nearest one.
private struct FitnessChart: View {
    let card: FitnessModel.Card
    let color: Color

    @State private var chosenDate: Date?

    var body: some View {
        // Many readings show as faint dots under their weekly median's line.
        let many = card.points.count > FitnessView.dotsAbove
        let line = many ? Fitness.weekly(card.points) : card.points
        let picked = chosenDate.flatMap { date in
            ChartReading.nearest(card.points, to: date.timeIntervalSinceReferenceDate) { $0.date.timeIntervalSinceReferenceDate }
        }.map { card.points[$0] }
        Chart {
            if let reference = card.reference {
                RectangleMark(yStart: .value("Low", reference.low), yEnd: .value("High", reference.high))
                    .foregroundStyle(Theme.text.opacity(0.07))
                RuleMark(y: .value("Middle", reference.middle))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(Theme.text2.opacity(0.6))
            }
            ForEach(line.indices, id: \.self) { index in
                LineMark(x: .value("Date", line[index].date), y: .value(card.unit, line[index].value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(color)
            }
            ForEach(card.points.indices, id: \.self) { index in
                PointMark(x: .value("Date", card.points[index].date), y: .value(card.unit, card.points[index].value))
                    .symbolSize(many ? 8 : 14)
                    .foregroundStyle(color.opacity(many ? 0.35 : 1))
            }
            if let picked {
                PointMark(x: .value("Date", picked.date), y: .value(card.unit, picked.value))
                    .symbolSize(50)
                    .foregroundStyle(color)
                readingRule(x: picked.date, ChartBubble(value: Format.number(picked.value, digits: card.digits), unit: card.unit,
                                                        when: Format.shortDate(Day(picked.date))))
            }
        }
        .chartXSelection(value: $chosenDate)
        .sensoryFeedback(.selection, trigger: picked?.date)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis {
            AxisMarks(values: Self.quarters(card.points)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel(format: .dateTime.month(.abbreviated)).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel().foregroundStyle(Theme.text2)
            }
        }
        .frame(height: 150)
        .padding(.top, 12)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityLabel("\(card.title) over the last year")
    }

    /// The first days of March, June, September and December inside the readings, leaving the last
    /// three weeks free so the final label isn't cut off.
    static func quarters(_ points: [FitnessPoint]) -> [Date] {
        guard let first = points.first?.date, let last = points.last?.date else { return [] }
        let calendar = Calendar.current
        var month = calendar.date(from: calendar.dateComponents([.year, .month], from: first)) ?? first
        var dates: [Date] = []
        while month < last.addingTimeInterval(-21 * 86_400) {
            if month > first, calendar.component(.month, from: month) % 3 == 0 { dates.append(month) }
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return dates
    }
}
