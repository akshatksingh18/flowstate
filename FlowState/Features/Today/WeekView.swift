import SwiftUI

/// Streaks and goals, and records and milestones; opens from Today's week row.
struct WeekView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var model: StreaksModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model {
                    streaks(model.streaks)
                    if !model.milestones.isEmpty { milestones(model.milestones) }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("This week")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: [sync.revision, data.revision]) {
            let lifts = data.lifts()
            model = StreaksModel.make(
                history: sync.history, foodDays: data.foodDays(), finishedLifts: lifts.finished, splitCount: lifts.splits.count,
                today: Day(.now), weekday: data.preferences.weekday, units: data.preferences.units
            )
        }
    }

    private func streaks(_ streaks: [StreaksModel.Streak]) -> some View {
        let colors = [Theme.food, Theme.sleep, Theme.strain]
        return RowsPanel("Streaks and goals", items: streaks.indices.map { index in
            RowItem(streaks[index].label, sub: streaks[index].sub, value: streaks[index].value,
                    viz: AnyView(MeterBar(fraction: streaks[index].fraction, color: colors[index % colors.count])))
        })
    }

    private func milestones(_ milestones: [StreaksModel.Milestone]) -> some View {
        Panel("Records and milestones", footer: "A green ring is reached; a grey one shows how close you are.") {
            // At most six rings, so a plain grid.
            Grid(horizontalSpacing: 8, verticalSpacing: 14) {
                ForEach(Array(stride(from: 0, to: milestones.count, by: 3)), id: \.self) { start in
                    GridRow(alignment: .top) {
                        ForEach(start..<min(start + 3, milestones.count), id: \.self) { index in
                            cell(milestones[index])
                        }
                    }
                }
            }
            .dynamicTypeSize(...TextSize.largestInTables)
        }
    }

    private func cell(_ milestone: StreaksModel.Milestone) -> some View {
        VStack(spacing: 5) {
            ScoreRing(fraction: milestone.fraction, color: milestone.reached ? Theme.accent : Theme.text2, size: 58,
                      text: milestone.value)
            Text(milestone.label).font(Theme.font(12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Text(milestone.sub).font(Theme.font(11)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
