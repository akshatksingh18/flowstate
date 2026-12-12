import SwiftUI

/// Today's read-only panels: the sentence, the scores, getting to know you, what is done and the Watch's values.
extension TodayView {
    func sentence(_ sentence: TodaySentence) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(sentence.title).font(Theme.font(21, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail = sentence.detail {
                Text(detail).font(Theme.font(15)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func scores(_ model: TodayModel, alerts: [HeartAlert]?) -> some View {
        // The scores explain themselves while one is still learning; after that, How this works does.
        ScoreCharts(scores: model.scores, weeks: model.weeks,
                    footer: model.isToday && model.scores.contains { !$0.isReady }
                        ? "How ready your body is, how hard it has worked and how well you slept. Tap one to see why." : nil,
                    day: model.day, alerts: alerts)
    }

    func learning(_ model: TodayModel) -> some View {
        RowsPanel("Getting to know you",
                  footer: "Your scores compare you with your own normal, so they need some days of data first.", items: model.learning.map { item in
            RowItem(item.label, sub: item.sub, value: "\(item.have)/\(item.need)",
                    viz: AnyView(MeterBar(fraction: Double(item.have) / Double(max(1, item.need)), color: Theme.color(item.tone))))
        })
    }

    func done(_ model: TodayModel) -> some View {
        RowsPanel(model.isToday ? "Done today" : "Done", items: model.done.map { row in
            RowItem(row.label, sub: row.sub, value: row.value, unit: row.unit)
        })
    }

    @ViewBuilder
    func watch(_ model: TodayModel) -> some View {
        if !model.watch.isEmpty {
            RowsPanel("From your Watch", items: model.watch.map { tile in
                RowItem(tile.label, sub: tile.sub, value: tile.value, unit: tile.unit.isEmpty ? nil : tile.unit, color: Theme.color(tile.tone),
                        viz: tile.trend.count >= 2 ? AnyView(Sparkline(values: tile.trend, color: Theme.color(tile.tone))) : nil)
            })
        } else if model.isToday {
            Panel("From your Watch") {
                Text("Nothing from your Watch today yet. Wear it and your readings show up here.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
            }
        }
    }
}
