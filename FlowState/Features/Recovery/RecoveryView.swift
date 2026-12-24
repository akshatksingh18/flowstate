import SwiftUI

/// Recovery: the score with the night's tags and Apple Watch's heart alerts, what moved it, HRV and Recovery over 30 days, and your tags.
struct RecoveryView: View {
    let sync: HealthSync
    let data: ScreenData
    @Binding var day: Day

    @State private var model: RecoveryModel?
    /// The night a finger rests on in the HRV chart.
    @State private var selected: Day?
    /// "Last night: Alcohol · 2, Late meal"; nil without tags.
    @State private var tagLine: String?
    @State private var effects: [TagEffect] = []
    /// The day's heart alerts from Apple Watch; read only, never an input.
    @State private var alerts: [HeartAlert]?
    @State private var explaining = false
    /// The last 30 nights' findings, up to the day shown.
    @State private var stoodOut: [StoodOut.Finding] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DayControl(day: $day, history: sync.history, weekday: data.preferences.weekday)
                ScoreSource(sync: sync, data: data, day: day, metric: .recovery)
                if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Recovery")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $explaining) {
            NavigationStack {
                HeartAlertView(day: day, alerts: alerts ?? []) { explaining = false }
            }
            .presentationDetents([.medium, .large])
        }
        .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) {
            model = RecoveryModel.make(history: sync.history, day: day, isToday: day == Day(.now))
            let logs = data.tagLogs(endingOn: day, days: 1)
            alerts = ScoreHistory(sync.history)[day]?.heartAlerts
            stoodOut = StoodOut.make(history: ScoreHistory(sync.history), through: day)
            tagLine = TagWords.night(logs.onNight(day, history: ScoreHistory(sync.history)).effective, drinks: logs.tags[day]?.drinks,
                                     isToday: day == Day(.now))
            effects = await TagsView.effects(data: data, history: sync.history, through: day)
        }
    }

    @ViewBuilder
    private func content(_ model: RecoveryModel) -> some View {
        let summary = model.summary
        if summary.isReady {
            RecoveryDial(score: summary).frame(maxWidth: .infinity)
            Text(model.headline).font(.headline)
            Text(model.explanation).font(.subheadline).foregroundStyle(Theme.text2)
        } else {
        HeroPanel(name: "Recovery", fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.isReady ? "of 100" : summary.unit, tag: summary.isReady ? summary.sub : nil,
                  symbol: "heart.fill", title: model.headline, sub: model.explanation)
        }
        if let tagLine {
            Text(tagLine).font(Theme.font(14)).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, -10)
        }
        if let alertLine = HeartAlertWords.pageLine(alerts, day: day) {
            HeartAlertLine(title: alertLine, sub: "What this is") { explaining = true }
                .padding(.top, -10)
        }

        if !model.drivers.isEmpty {
            RowsPanel("What moved it", items: model.drivers.map { driver in
                          RowItem(driver.label, sub: driver.sub, unit: driver.change,
                                  viz: AnyView(ShareBar(share: driver.share, color: driver.share >= 0 ? Theme.green : Theme.red)))
                      })
        }
        if !model.lastNight.isEmpty {
            RowsPanel(day == Day(.now) ? "Last night's vitals" : "That night's vitals",
                      trailing: model.ranged > 0 ? "\(model.outside) of \(model.ranged) outside" : nil,
                      footer: model.ranged > 0 ? "Outside means unusual for you, not ill. Your range holds about 19 nights in 20." : nil,
                      items: model.lastNight.map { reading in
                          RowItem(reading.label, sub: reading.sub, value: reading.value, unit: reading.unit.isEmpty ? nil : reading.unit,
                                  color: reading.range?.isOut == true ? Theme.yellow : nil,
                                  viz: reading.range.map { AnyView(RangeBar(mark: $0)) })
                      })
        }

        if model.ranged > 0 || !stoodOut.isEmpty { stoodOutPanel }

        if model.hrv.count >= 2 {
            Panel(summary.isReady ? "HRV, \(RecoveryModel.chartDays) nights" : "HRV so far",
                  trailing: model.hrvMean.last.map { "7-night average \(Format.number($0.value)) ms" }) {
                let shown = selected ?? model.hrv.last?.day ?? model.day
                let value = model.hrv.first { $0.day == shown }?.value
                let title = Format.dayTitle(shown, today: Day(.now))
                ChartHeadline(label: selected == nil && shown != model.day ? "Latest, \(title)" : title,
                              value: value.map { Format.number($0) }, unit: "ms",
                              words: value.flatMap { value in model.hrvUsual.map { usualWords($0, value) } })
                UsualChart(values: model.hrv, usual: model.hrvUsual, color: Theme.heart,
                           first: model.day.adding(days: 1 - RecoveryModel.chartDays), last: model.day, selected: $selected, height: 150)
                    .padding(.top, 10)
            }
        }

        if model.scores.count >= 2 {
            Panel("Recovery, 30 days") {
                DailyBarChart(bars: model.scores.map { day in
                    DailyBarChart.Bar(id: day.day.key, label: Format.shortDate(day.day), value: day.score, color: Theme.color(.band(day.band)))
                }, maximum: 100, labelEvery: 7)
            }
        }

        if !effects.isEmpty { tags }
        HowLink(how: .recovery())
    }

    /// Findings newest first, or a line saying there were none.
    private var stoodOutPanel: some View {
        Panel("What stood out", trailing: "\(StoodOut.days) days",
              footer: "Unusual for you, not a sign of illness. Worked out from your nights each time; heart alerts are Apple Watch's.",
              flush: !stoodOut.isEmpty) {
            if stoodOut.isEmpty {
                Text("Nothing stood out in \(StoodOut.days) days.").font(Theme.font(15)).foregroundStyle(Theme.text2)
            } else {
                ForEach(stoodOut.indices, id: \.self) { index in
                    if index > 0 { Divider().overlay(Theme.edge) }
                    let finding = stoodOut[index]
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: StoodOut.symbol(finding.kind))
                            .font(Theme.font(14, weight: .semibold))
                            .foregroundStyle(finding.kind == .alert ? Theme.heart : Theme.yellow)
                            .frame(width: 30, height: 30)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.surfaceHigh))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(finding.title).font(Theme.font(15, weight: .semibold))
                            Text(StoodOut.when(finding, today: Day(.now))).font(Theme.font(13)).foregroundStyle(Theme.text2)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// A line per tag naming only what is clearly different; each opens the Tags page.
    private var tags: some View {
        Panel("Your tags", trailing: "\(TagEffect.days) days",
              footer: "A pattern in your nights, not proof of a cause. Late caffeine, meals and workouts tag themselves from your logs.",
              flush: true) {
            ForEach(Array(effects.enumerated()), id: \.element.name) { index, effect in
                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                NavigationLink(value: TagsRoute()) {
                    RowView(item: RowItem(
                        TagName.shown(effect.name), sub: effect.isReady ? "\(TagWords.counts(effect)) · \(TagWords.summary(effect))" : TagWords.summary(effect),
                        viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                    ))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens your tags")
            }
        }
    }

    private func usualWords(_ usual: UsualRange, _ value: Double) -> String {
        "\(UsualRange.words(usual.place(value))) \(Format.number(usual.low))–\(Format.number(usual.high))"
    }
}
