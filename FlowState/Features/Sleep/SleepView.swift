import Charts
import SwiftUI

/// Sleep: the score and its parts, stages, heart rate overnight, tonight's need and the nights behind it, and recent sleep times with their regularity.
struct SleepView: View {
    let sync: HealthSync
    let data: ScreenData
    @Binding var day: Day

    @State private var model: SleepModel?
    /// The night under a finger on the sleep-times chart, by its day's key.
    @State private var chosenNight: String?
    /// The night's heart rate, read from Health after the model.
    @State private var nightHeart: NightHeart?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DayControl(day: $day, history: sync.history, weekday: data.preferences.weekday)
                ScoreSource(sync: sync, data: data, day: day, metric: .sleepScore)
                if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Sleep")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: DayLoad(day: day, revision: sync.revision)) {
            let made = SleepModel.make(history: sync.history, profile: sync.profile, day: day, isToday: day == Day(.now),
                                       target: data.preferences.sleepTarget)
            model = made
            nightHeart = nil
            nightHeart = await readNightHeart(made.night)
        }
    }

    @ViewBuilder
    private func content(_ model: SleepModel) -> some View {
        let summary = model.summary
        HeroPanel(name: "Sleep", fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.isReady ? "of 100" : summary.unit, symbol: "moon.fill", title: model.headline, sub: model.explanation)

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

        if let nightHeart { NightHeartPanel(heart: nightHeart, usual: model.sleepingHeartUsual) }

        if day == Day(.now) {
            needPanel(model)
            if model.owedNights.count >= 2 { OwedSleepPanel(nights: model.owedNights, need: model.need) }
        }

        if model.bedtimes.count >= 2 {
            Panel("Sleep times, \(SleepModel.bedtimeNights) nights", footer: bedtimeFooter(model)) {
                VStack(alignment: .leading, spacing: 14) {
                    regularity(model)
                    bedtimeChart(model)
                    if let shift = model.weekendShift {
                        Text(SleepModel.weekendWords(shift)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    }
                }
            }
        }

        if let breathing = model.breathing { breathingPanel(breathing, model: model) }

        if let daylight = model.daylight { daylightPanel(daylight, usual: model.daylightUsual) }

        HowLink(how: .sleep(range: model.needRange))
    }

    private func readNightHeart(_ window: DateInterval?) async -> NightHeart? {
        guard let window else { return nil }
        if DemoMode.isOn { return NightHeart.make(DemoData.nightHeart(window), window: window) }
        do {
            return NightHeart.make(try await HeartRateReader.read(window), window: window)
        } catch {
            if !HealthProblem.isUnconnected(error) { data.report("Overnight heart rate couldn't be read: \(HealthProblem.words(error))") }
            return nil
        }
    }

    private func needPanel(_ model: SleepModel) -> some View {
        let recorded = !model.owedNights.isEmpty
        return RowsPanel("Sleep you need tonight", items: [
            RowItem("Your target", value: Format.hoursMinutes(model.need.target)),
            RowItem("Sleep debt, \(SleepScore.debtNights) nights",
                    sub: SleepModel.debtWords(model.need.debt, nights: model.owedNights.count),
                    value: recorded ? Format.signedDuration(model.need.debt / 4) : "—"),
            RowItem("Nap today", value: recorded || model.need.naps > 0 ? Format.signedDuration(-model.need.naps) : "—"),
            RowItem("Aim for", sub: "Kept within \(Format.number(model.needRange.lowerBound))–\(Format.number(model.needRange.upperBound)) h",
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
        let regular = "Regularity: how often you're asleep or awake at the same clock time on days in a row; 100 is the same every day. It isn't part of the score."
        guard let usual = model.usualBedtime else {
            return "Regular bedtimes count after \(SleepScore.minimumConsistencyNights) nights. " + regular
        }
        return "Dashed: your usual bedtime, \(Format.clock(minutesAfterNoon: usual)); shaded: full points. " + regular
    }

    /// Apple's breathing disturbances against your own usual, as context: never scored, and yellow
    /// only above your usual.
    private func breathingPanel(_ value: Double, model: SleepModel) -> some View {
        let above = model.breathingUsual?.place(value) == .above
        let sub = model.breathingUsual.map { UsualRange.sentence($0.place(value)) + " \(Format.number($0.low, digits: 1))–\(Format.number($0.high, digits: 1))" }
            ?? "Your usual shows after \(UsualRange.minimumCount) nights"
        let spark = model.breathingNights.count >= 2 ? AnyView(Sparkline(values: model.breathingNights, color: above ? Theme.yellow : Theme.sleep)) : nil
        return RowsPanel("Breathing", footer: "Apple's count of brief pauses or shallow breaths an hour of sleep. Context, not a diagnosis; Apple's own sleep apnoea alert is the one to act on.",
                         items: [RowItem("Breathing disturbances", sub: sub, value: Format.number(value, digits: 1), unit: "/h",
                                         color: above ? Theme.yellow : nil, viz: spark)])
    }

    /// The day's daylight before the night, as context: it isn't scored.
    private func daylightPanel(_ minutes: Double, usual: UsualRange?) -> some View {
        let sub = usual.map { UsualRange.sentence($0.place(minutes)) + " \(Format.number($0.low))–\(Format.number($0.high)) min" }
        return RowsPanel("The day before", footer: "Brighter days and darker nights went with longer life in 88,905 people; the study observed, it didn't test.",
                         items: [RowItem("Time in daylight", sub: sub, value: Format.number(minutes), unit: "min")])
    }

    /// The Sleep Regularity Index and where it sits in your usual, or how long until it shows.
    @ViewBuilder
    private func regularity(_ model: SleepModel) -> some View {
        if let value = model.regularity {
            VStack(alignment: .leading, spacing: 2) {
                Text("Regularity").font(Theme.font(13)).foregroundStyle(Theme.text2)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Format.number(value)).font(Theme.number(30, weight: .medium))
                    Text("of 100").font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                if let usual = model.regularityUsual {
                    Text(UsualRange.sentence(usual.place(value)) + " \(Format.number(usual.low))–\(Format.number(usual.high))")
                        .font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            Text("Regularity shows after \(SleepRegularity.minimumPairs) pairs of nights in a row.")
                .font(Theme.font(13)).foregroundStyle(Theme.text2)
        }
    }

    private func bedtimeChart(_ model: SleepModel) -> some View {
        let edges = model.bedtimes.flatMap { [$0.onset, $0.wake] } + (model.usualBedtime.map { [$0] } ?? [])
        let low = ((edges.min() ?? 600) - 30)
        let high = ((edges.max() ?? 1_200) + 30)
        let hourStep = high - low > 600 ? 180 : 120
        return Chart {
            if let usual = model.usualBedtime {
                RectangleMark(xStart: .value("From", usual - SleepModel.fullPointsWindow), xEnd: .value("To", usual + SleepModel.fullPointsWindow))
                    .foregroundStyle(Theme.sleep.opacity(0.15))
                RuleMark(x: .value("Usual", usual))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(Theme.text2)
            }
            ForEach(model.bedtimes, id: \.day) { night in
                BarMark(xStart: .value("Asleep", night.onset), xEnd: .value("Awake", night.wake),
                        y: .value("Night", night.day.key), height: .fixed(7))
                    .clipShape(Capsule())
                    .foregroundStyle(night.day.key == chosenNight || (chosenNight == nil && night.isLast) ? Theme.sleep : Theme.sleep.opacity(0.5))
            }
            if let night = model.bedtimes.first(where: { $0.day.key == chosenNight }) {
                readingRule(y: night.day.key, ChartBubble(
                    value: "\(Format.clock(minutesAfterNoon: night.onset))–\(Format.clock(minutesAfterNoon: night.wake))",
                    when: Format.shortDate(night.day)))
            }
        }
        .chartYSelection(value: $chosenNight)
        .sensoryFeedback(.selection, trigger: chosenNight)
        .chartXScale(domain: low...high)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: Array(stride(from: (Int(low) / hourStep + 1) * hourStep, through: Int(high), by: hourStep))) { value in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let minutes = value.as(Int.self) {
                        Text(Format.clock(minutesAfterNoon: Double(minutes))).font(.system(size: 11)).foregroundStyle(Theme.text2)
                    }
                }
            }
        }
        .frame(height: CGFloat(max(model.bedtimes.count, 4)) * 11 + 24)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep times of the last \(model.bedtimes.count) nights")
    }
}
