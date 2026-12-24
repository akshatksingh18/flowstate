import Charts
import SwiftUI

/// Strain: the day's score, its heart rate against the quiet level, workouts, anchors and the week.
struct StrainView: View {
    let sync: HealthSync
    let data: ScreenData
    @Binding var day: Day

    @State private var model: StrainModel?
    /// Minutes after midnight under a finger on the heart-rate chart.
    @State private var chosenMinute: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DayControl(day: $day, history: sync.history, weekday: data.preferences.weekday)
                ScoreSource(sync: sync, data: data, day: day, metric: .strain)
                if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Strain")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: DayLoad(day: day, revision: sync.revision)) {
            chosenMinute = nil
            model = StrainModel.make(history: sync.history, profile: sync.profile, day: day, isToday: day == Day(.now),
                                     weekday: data.preferences.weekday)
        }
    }

    @ViewBuilder
    private func content(_ model: StrainModel) -> some View {
        let summary = model.summary
        HeroPanel(name: "Strain", fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.unit, symbol: "flame.fill", title: model.headline, sub: model.explanation)

        if model.heartRate.count >= 2 {
            Panel(day == Day(.now) ? "Heart rate today" : "Heart rate that day", footer: footer(model)) { heartRateChart(model) }
        }

        if !model.hourlySteps.isEmpty {
            Panel("Steps by hour", footer: StrainModel.stepsSentence(model.hourlySteps)) {
                DailyBarChart(bars: model.hourlySteps.map { hour in
                    DailyBarChart.Bar(id: "\(hour.hour)", label: hour.label, value: hour.steps, color: Theme.strain,
                                      when: "From \(hour.label)")
                }, labelEvery: 6)
            }
        }

        if !model.workouts.isEmpty {
            RowsPanel("Workouts", trailing: "strain", items: model.workouts.map { line in
                          RowItem(line.label, sub: line.sub, value: line.strain.map { Format.number($0, digits: 1) } ?? "—",
                                  viz: AnyView(MeterBar(fraction: (line.strain ?? 0) / 21, color: Theme.strain, width: 60)))
                      })
        }

        RowsPanel("Your heart-rate levels", items: model.anchors.map {
            RowItem($0.label, sub: $0.sub, value: $0.value, unit: $0.unit.isEmpty ? nil : $0.unit)
        })

        if model.week.contains(where: { $0.strain != nil }) {
            Panel(model.week.contains { $0.isToday } ? "This week" : "That week") {
                DailyBarChart(bars: model.week.map { day in
                    DailyBarChart.Bar(id: day.day.key, label: day.label, value: day.strain ?? 0, color: Theme.strain)
                }, maximum: 21, digits: 1)
            }
        }

        if let load = model.weekLoad {
            Panel("This week against your usual", footer: load.sentence) {
                let top = max(load.thisWeek, load.usual)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text("This week").font(Theme.font(13))
                        MeterBar(fraction: load.thisWeek / top, color: Theme.strain, width: 150, height: 8)
                        Text("\(Format.number(load.ratio * 100))%").font(Theme.number(13))
                    }
                    GridRow {
                        Text("Usual week").font(Theme.font(13))
                        MeterBar(fraction: load.usual / top, color: Theme.text2, width: 150, height: 8)
                        Text("\(load.weeks)-week average").font(Theme.font(12)).foregroundStyle(Theme.text2)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }

        HowLink(how: .strain)
    }

    /// The 5-minute point nearest the finger.
    private func chosen(_ model: StrainModel) -> StrainModel.HeartRatePoint? {
        guard let chosenMinute else { return nil }
        return ChartReading.nearest(model.heartRate, to: Double(chosenMinute)) { Double($0.minute) }.map { model.heartRate[$0] }
    }

    private func footer(_ model: StrainModel) -> String {
        var parts: [String] = []
        if !model.workoutSpans.isEmpty { parts.append("Shaded: workouts.") }
        if let quiet = model.quietHeartRate {
            parts.append("Dashed: awake but resting (\(Format.number(quiet)) bpm).")
        }
        return parts.isEmpty ? "Your heart rate while awake, averaged over 5 minutes." : parts.joined(separator: " ")
    }

    private func heartRateChart(_ model: StrainModel) -> some View {
        let first = model.heartRate.first?.minute ?? 0
        let last = model.heartRate.last?.minute ?? 1440
        let shown = model.heartRate.map(\.bpm) + (model.quietHeartRate.map { [$0] } ?? [])
        return Chart {
            ForEach(model.workoutSpans.indices, id: \.self) { index in
                let span = model.workoutSpans[index]
                RectangleMark(xStart: .value("Start", span.lowerBound), xEnd: .value("End", span.upperBound))
                    .foregroundStyle(Theme.strain.opacity(0.15))
            }
            if let quiet = model.quietHeartRate {
                RuleMark(y: .value("Quiet", quiet))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(Theme.text2)
            }
            ForEach(model.heartRate, id: \.minute) { point in
                LineMark(x: .value("Time", point.minute), y: .value("bpm", point.bpm))
                    .lineStyle(StrokeStyle(lineWidth: 1.6))
                    .foregroundStyle(Theme.strain)
            }
            if let point = chosen(model) {
                PointMark(x: .value("Time", point.minute), y: .value("bpm", point.bpm))
                    .symbolSize(50)
                    .foregroundStyle(Theme.strain)
                readingRule(x: point.minute, ChartBubble(value: Format.number(point.bpm), unit: "bpm",
                                                         when: String(format: "%02d:%02d", point.minute / 60, point.minute % 60)))
            }
        }
        .chartXSelection(value: $chosenMinute)
        .sensoryFeedback(.selection, trigger: chosen(model)?.minute)
        .chartXScale(domain: first...last)
        .chartYScale(domain: ((shown.min() ?? 60) - 10)...((shown.max() ?? 120) + 10))
        .chartXAxis {
            AxisMarks(preset: .aligned, values: stride(from: 0, through: 1440, by: 240).filter { (first...last).contains($0) }) { value in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let minute = value.as(Int.self) {
                        Text(String(format: "%02d:00", minute / 60)).font(.system(size: 11)).foregroundStyle(Theme.text2)
                    }
                }
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 160)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate, \(Format.number(model.heartRate.map(\.bpm).min() ?? 0)) to \(Format.number(model.heartRate.map(\.bpm).max() ?? 0)) bpm")
    }
}
