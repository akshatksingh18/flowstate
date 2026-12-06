import SwiftUI

/// Recovery: the score, what moved it, HRV and Recovery over 30 days.
struct RecoveryView: View {
    let sync: HealthSync
    let data: ScreenData
    @Binding var day: Day

    @State private var model: RecoveryModel?
    /// The night a finger rests on in the HRV chart.
    @State private var selected: Day?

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
        .navigationTitle("Recovery")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: DayLoad(day: day, revision: sync.revision)) {
            model = RecoveryModel.make(history: sync.history, day: day, isToday: day == Day(.now))
        }
    }

    @ViewBuilder
    private func content(_ model: RecoveryModel) -> some View {
        let summary = model.summary
        HeroPanel(name: "Recovery", fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.isReady ? "of 100" : summary.unit, tag: summary.isReady ? summary.sub : nil,
                  title: model.headline, sub: model.explanation)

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

        HowLink(how: .recovery())
    }

    private func usualWords(_ usual: UsualRange, _ value: Double) -> String {
        "\(UsualRange.words(usual.place(value))) \(Format.number(usual.low))–\(Format.number(usual.high))"
    }
}
