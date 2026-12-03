import Charts
import SwiftUI

/// Cardio fitness and heart-rate recovery from the Watch, read from Apple Health when the page opens:
/// each one's trend in words and its year as a chart. Opens from Workouts.
struct FitnessView: View {
    let data: ScreenData

    @State private var model: FitnessModel?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model {
                    card(model.vo2Max, color: Theme.strain)
                    card(model.recovery, color: Theme.heart)
                    HowLink(how: .fitness())
                } else if let error {
                    Text(error).font(.caption).foregroundStyle(Theme.red)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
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
                model = FitnessModel.make(readings, now: now)
            } catch {
                self.error = "Fitness couldn't be read from Health: \(error.localizedDescription)"
            }
        }
    }

    private func card(_ card: FitnessModel.Card, color: Color) -> some View {
        Panel(card.title, footer: card.detail) {
            Text(card.headline).font(Theme.font(17, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            if card.points.count >= 2 {
                Chart(card.points.indices, id: \.self) { index in
                    let point = card.points[index]
                    LineMark(x: .value("Date", point.date), y: .value(card.unit, point.value))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(color)
                    PointMark(x: .value("Date", point.date), y: .value(card.unit, point.value))
                        .symbolSize(14)
                        .foregroundStyle(color)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 3)) { _ in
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
        }
    }
}
