import Charts
import SwiftUI

/// Sleep: the score and its parts, stages, tonight's need and recent bedtimes.
struct SleepView: View {
    let sync: HealthSync
    let data: ScreenData
    @Binding var day: Day

    @State private var model: SleepModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DayControl(day: $day, history: sync.history, weekday: data.preferences.weekday)
                if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Sleep")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: DayLoad(day: day, revision: sync.revision)) {
            model = SleepModel.make(history: sync.history, profile: sync.profile, day: day, isToday: day == Day(.now),
                                    target: data.preferences.sleepTarget)
        }
    }

    @ViewBuilder
    private func content(_ model: SleepModel) -> some View {
        let summary = model.summary
        HeroPanel(name: "Sleep", fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.isReady ? "of 100" : summary.unit, title: model.headline, sub: model.explanation)

        if !model.parts.isEmpty {
            RowsPanel("What made the score", items: model.parts.map { part in
                RowItem(part.label, sub: part.sub,
                        value: part.points.map { Format.number($0) } ?? "—",
                        unit: part.points == nil ? nil : "/ \(Format.number(part.maximum))",
                        viz: part.points.map { AnyView(MeterBar(fraction: $0 / part.maximum, color: Theme.sleep)) })
            })
        }

        if !model.stages.isEmpty {
            Panel("Stages", trailing: "estimate") {
                if let timeline = model.timeline {
                    VStack(alignment: .leading, spacing: 12) {
                        SleepTimelineView(timeline: timeline, color: color)
                        FlowLegend(items: model.stages.reversed().map { (color($0.name), "\($0.name) \(Format.hoursMinutes($0.seconds))") })
                    }
                } else {
                    ProportionBar(parts: model.stages.map { stage in
                        ProportionBar.Part(name: stage.name, value: stage.seconds, color: color(stage.name),
                                           detail: Format.hoursMinutes(stage.seconds))
                    })
                }
            }
        }

        if day == Day(.now) { needPanel(model) }

        if model.bedtimes.count >= 2 {
            Panel("Bedtimes, \(SleepModel.bedtimeNights) nights", footer: bedtimeFooter(model)) { bedtimeChart(model) }
        }

        HowLink(how: .sleep(range: model.needRange))
    }

    private func needPanel(_ model: SleepModel) -> some View {
        RowsPanel("Sleep you need tonight", items: [
            RowItem("Your target", value: Format.hoursMinutes(model.need.target)),
            RowItem("Sleep debt, \(SleepScore.debtNights) nights",
                    sub: model.need.debt < 60 ? "You're caught up" : "You're \(Format.hoursMinutes(model.need.debt)) short; tonight makes up a quarter",
                    value: Format.signedDuration(model.need.debt / 4)),
            RowItem("Nap today", value: Format.signedDuration(-model.need.naps)),
            RowItem("Aim for", sub: "Kept within \(Format.number(model.needRange.lowerBound))–\(Format.number(model.needRange.upperBound)) h for your age",
                    value: Format.hoursMinutes(model.need.need), emphasised: true),
        ])
    }

    private func color(_ stage: String) -> Color {
        switch stage {
        case "Deep": Theme.sleep
        case "Core": Theme.sleep.opacity(0.75)
        case "REM": Theme.sleep.opacity(0.5)
        case "Awake": Theme.text2.opacity(0.6)
        default: Theme.sleep.opacity(0.35)
        }
    }

    private func bedtimeFooter(_ model: SleepModel) -> String {
        guard let usual = model.usualBedtime else {
            return "Regular bedtimes count after \(SleepScore.minimumConsistencyNights) nights."
        }
        return "Dashed: your usual bedtime, \(Format.clock(minutesAfterNoon: usual)). Shaded: full points. Large dot: \(day == Day(.now) ? "last night" : "this night")."
    }

    private func bedtimeChart(_ model: SleepModel) -> some View {
        let onsets = model.bedtimes.map(\.onset) + (model.usualBedtime.map { [$0] } ?? [])
        let low = ((onsets.min() ?? 600) - 30)
        let high = ((onsets.max() ?? 720) + 30)
        return Chart {
            if let usual = model.usualBedtime {
                RectangleMark(xStart: .value("From", usual - SleepModel.fullPointsWindow), xEnd: .value("To", usual + SleepModel.fullPointsWindow))
                    .foregroundStyle(Theme.sleep.opacity(0.15))
                RuleMark(x: .value("Usual", usual))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(Theme.text2)
            }
            ForEach(model.bedtimes.indices, id: \.self) { index in
                let bedtime = model.bedtimes[index]
                PointMark(x: .value("Bedtime", bedtime.onset), y: .value("Row", index % 4))
                    .symbolSize(bedtime.isLast ? 90 : 40)
                    .foregroundStyle(bedtime.isLast ? Theme.sleep : Theme.text2.opacity(0.55))
            }
        }
        .chartXScale(domain: low...high)
        .chartYScale(domain: -1...4)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: Array(stride(from: (Int(low) / 60 + 1) * 60, through: Int(high), by: 60))) { value in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let minutes = value.as(Int.self) {
                        Text(Format.clock(minutesAfterNoon: Double(minutes))).font(.system(size: 11)).foregroundStyle(Theme.text2)
                    }
                }
            }
        }
        .frame(height: 80)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bedtimes of recent nights")
    }
}
