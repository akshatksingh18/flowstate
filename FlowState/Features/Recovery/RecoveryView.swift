import SwiftUI

/// Recovery: the score, what moved it, HRV and Recovery over 30 days, and how it is made.
struct RecoveryView: View {
    let sync: HealthSync

    @State private var model: RecoveryModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .flowPage()
        .navigationTitle("Recovery")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: sync.revision) {
            model = RecoveryModel.make(history: sync.history, today: Day(.now))
        }
    }

    @ViewBuilder
    private func content(_ model: RecoveryModel) -> some View {
        let summary = model.summary
        HeroPanel(fraction: summary.fraction, tone: summary.tone, text: summary.text,
                  unit: summary.isReady ? "of 100" : summary.unit, title: model.headline, sub: model.explanation)

        if !model.drivers.isEmpty {
            RowsPanel("What moved it",
                      footer: "Each bar is that input's weighted share of the night's difference from usual. Breathing and temperature count only when they rise.",
                      items: model.drivers.map { driver in
                          RowItem(driver.label, sub: driver.sub, unit: driver.change,
                                  viz: AnyView(ShareBar(share: driver.share, color: driver.share >= 0 ? Theme.green : Theme.red)))
                      })
        } else if !model.lastNight.isEmpty {
            RowsPanel("Last night", items: model.lastNight.map { RowItem($0.label, sub: $0.sub, value: $0.value, unit: $0.unit.isEmpty ? nil : $0.unit) })
        }

        if model.hrv.count >= 2 {
            Panel(summary.isReady ? "HRV, 30 nights" : "HRV so far",
                  trailing: model.hrvMean.last.map { "7-night mean \(Format.number($0.value)) ms" },
                  footer: model.hrvRange == nil
                      ? "Line: 7-night mean. Dots: each night."
                      : "Shaded: your normal range. Line: 7-night mean. Dots: each night.") {
                NightlyLineChart(values: model.hrv, mean: model.hrvMean, range: model.hrvRange, color: Theme.recovery, unit: "ms")
            }
        }

        if model.scores.count >= 2 {
            Panel("Recovery, 30 days") {
                DailyBarChart(bars: model.scores.map { day in
                    DailyBarChart.Bar(id: day.day.key, label: Format.shortDate(day.day), value: day.score, color: Theme.color(.band(day.band)))
                }, maximum: 100, labelEvery: 7)
            }
        }

        RowsPanel("Inputs and weights",
                  footer: "Each input is compared with your last \(Recovery.baselineNights) nights. 50 is a usual night.",
                  items: Recovery.Input.allCases.map { input in
                      RowItem(RecoveryModel.name(input), unit: weightText(input))
                  })
    }

    private func weightText(_ input: Recovery.Input) -> String {
        let percent = "\(Format.number(input.weight * 100))%"
        switch input {
        case .sleep: return "\(percent), adds at most one step"
        case .respiratoryRate, .wristTemperature: return "\(percent), rises only"
        default: return percent
        }
    }
}
