import Charts
import SwiftUI

/// The Food tab: one day's diary against the goal, the week's calorie bank and the maintenance
/// estimate.
struct FoodView: View {
    private struct Reload: Equatable {
        let day: Day
        let revision: Int
    }

    let sync: HealthSync
    let data: ScreenData

    @State private var day = Day(.now)
    @State private var model: FoodModel?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    stepper
                    if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .flowPage()
            .navigationTitle("Food")
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .task(id: Reload(day: day, revision: sync.revision)) {
                let today = Day(.now)
                model = FoodModel.make(data.diary(on: day, profile: sync.profile, history: sync.history), today: today)
            }
        }
    }

    private var stepper: some View {
        let today = Day(.now)
        return HStack {
            Button { day = day.adding(days: -1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 36) }
                .accessibilityLabel("Previous day")
            Spacer()
            Text(model?.title ?? FoodModel.title(day, today: today, calendar: .current))
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            Button { day = day.adding(days: 1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 36) }
                .disabled(day >= today)
                .accessibilityLabel("Next day")
        }
        .foregroundStyle(Theme.text)
        .background(Capsule().fill(Theme.surfaceHigh))
    }

    @ViewBuilder
    private func content(_ model: FoodModel) -> some View {
        Panel(footer: model.summary) { top(model) }

        ForEach(model.meals.indices, id: \.self) { index in
            let meal = model.meals[index]
            RowsPanel(meal.title, trailing: meal.kcal > 0 ? "\(Format.number(meal.kcal)) kcal" : nil,
                      items: meal.lines.isEmpty
                          ? [RowItem("Nothing logged")]
                          : meal.lines.map { RowItem($0.label, sub: $0.sub, value: $0.kcal.map { Format.number($0) } ?? "—", unit: "kcal") })
        }

        if let bank = model.bank { self.bank(bank) }

        if let dinner = model.dinner {
            Panel("Protein left for dinner", footer: "Saved meals that close the protein gap and stay within the goal.") {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Format.number(dinner.protein)).font(Theme.number(26, weight: .bold))
                    Text("g protein · \(Format.number(dinner.kcal)) kcal left").font(.system(size: 13)).foregroundStyle(Theme.text2)
                }
                ForEach(dinner.options.indices, id: \.self) { index in
                    let option = dinner.options[index]
                    Rectangle().fill(Theme.line).frame(height: 1)
                    RowView(item: RowItem(option.label, sub: option.sub, value: option.value, unit: "kcal"))
                }
            }
        }

        if !model.maintenance.isEmpty {
            RowsPanel("Maintenance estimate", trailing: "kcal", footer: model.maintenanceNote, items: model.maintenance.map {
                RowItem($0.label, sub: $0.sub, value: $0.value, emphasised: $0.emphasised)
            })
        } else if let note = model.maintenanceNote {
            Text(note).font(.caption).foregroundStyle(Theme.text2).padding(.horizontal, 16)
        }
    }

    private func top(_ model: FoodModel) -> some View {
        let left = model.goal.map { $0 - model.eaten }
        return HStack(spacing: 16) {
            ScoreRing(fraction: model.goal.map { $0 > 0 ? model.eaten / $0 : 0 } ?? 0, color: Theme.accent, size: 104,
                      text: Format.number(left.map { abs($0) } ?? model.eaten),
                      sub: left.map { $0 >= 0 ? "kcal left" : "kcal over" } ?? "kcal eaten")
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                ForEach(model.macros.indices, id: \.self) { index in
                    let macro = model.macros[index]
                    GridRow {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(macro.name).font(.system(size: 13))
                            Text("\(Format.number(macro.eaten))\(macro.goal.map { " / \(Format.number($0))" } ?? "") g")
                                .font(Theme.number(11.5, weight: .regular)).foregroundStyle(Theme.text2)
                        }
                        MeterBar(fraction: macro.goal.map { $0 > 0 ? macro.eaten / $0 : 0 } ?? 0, color: Theme.accent, width: 96, height: 6)
                    }
                }
            }
        }
    }

    private func bank(_ bank: FoodModel.Bank) -> some View {
        Panel("This week's calories", trailing: bank.range, footer: bank.footnote) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Format.number(bank.weekLeft)).font(Theme.number(26, weight: .bold))
                    Text("kcal left this week").font(.system(size: 13)).foregroundStyle(Theme.text2)
                }
                Spacer()
                Text("\(Format.signed(bank.banked)) banked").font(.caption).foregroundStyle(Theme.text2)
            }
            weekChart(bank).padding(.vertical, 10)
            ForEach(bank.rows.indices, id: \.self) { index in
                let row = bank.rows[index]
                Rectangle().fill(Theme.line).frame(height: 1)
                RowView(item: RowItem(row.label, sub: row.sub, value: row.value, emphasised: row.emphasised))
            }
        }
    }

    /// Each day's food against the goal line; today's bar shows the room left to its allowance.
    private func weekChart(_ bank: FoodModel.Bank) -> some View {
        Chart {
            ForEach(bank.bars.indices, id: \.self) { index in
                let bar = bank.bars[index]
                let eaten = bar.eaten ?? 0
                if bar.isToday && bank.allowance > eaten {
                    BarMark(x: .value("Day", bar.label), yStart: .value("kcal", eaten), yEnd: .value("kcal", bank.allowance), width: .ratio(0.64))
                        .cornerRadius(3)
                        .foregroundStyle(Theme.accent.opacity(0.18))
                }
                BarMark(x: .value("Day", bar.label), yStart: .value("kcal", 0), yEnd: .value("kcal", eaten), width: .ratio(0.64))
                    .cornerRadius(3)
                    .foregroundStyle((eaten > bank.goal ? Theme.yellow : Theme.accent).opacity(bar.isToday ? 0.55 : 1))
            }
            RuleMark(y: .value("Goal", bank.goal))
                .foregroundStyle(Theme.text2)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("goal \(Format.number(bank.goal))").font(.system(size: 10)).foregroundStyle(Theme.text2)
                }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.system(size: 10)).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 120)
        .accessibilityLabel("Calories each day this week against the goal")
    }
}
