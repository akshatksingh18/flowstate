import Charts
import SwiftUI

struct PartialDayToggle: View {
    let data: ScreenData
    let day: Day
    var body: some View {
        Toggle(isOn: Binding(get: { data.preferences.partial(day) }, set: { enabled in
            data.setPreferences { $0.setPartial(enabled, day: day) }
        })) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Partial log")
                Text("Leave this day out of the weekly bank and estimates.").font(.caption).foregroundStyle(Theme.text2)
            }
        }.tint(Theme.food)
    }
}

struct MealNotesPanel: View {
    let data: ScreenData
    let day: Day
    @Binding var toast: UndoToast?

    var body: some View {
        NotePanel(data: data, day: day, category: .meal)
        NotesLink(data: data)
        DetailSection("Water", symbol: "drop") {
            WaterPanel(data: data, day: day, units: data.preferences.units, toast: $toast)
        }
    }
}

/// The Food tab's daily budget and macros; under This week the Calorie bank card (what's banked since the
/// week's first day, today's choice to share it or use it all, and what today can eat), then the week's
/// calories with their chart.
extension FoodView {
    func top(_ model: FoodModel) -> some View {
        let left = model.incompleteEnergy ? nil : model.remaining
        let category = left.map { $0 < 0 ? "over" : "left" } ?? "logged"
        let total = units.energyText(model.eaten)
        let budget = model.budget.map { units.energyText($0) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(units.energyText(abs(left ?? model.eaten))).font(Theme.number(50, weight: .medium))
                Text("\(units.energyName) \(category)").font(Theme.font(17)).foregroundStyle(Theme.text2)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            if let goal = model.budget, let budget {
                let fraction = goal > 0 ? min(1, max(0, model.eaten / goal)) : 0
                HStack(spacing: 3) {
                    ForEach(0..<32, id: \.self) { index in
                        Capsule().fill(Double(index) < (fraction * 32).rounded() ? Theme.food : Theme.track)
                            .frame(height: 12)
                    }
                }.accessibilityHidden(true)
                Text("\(total) of \(budget) \(units.energyName)" + (model.usesBank ? " · Includes bank" : ""))
                    .font(Theme.font(15)).foregroundStyle(Theme.text2)
            }
            if model.incompleteEnergy {
                Text("Some foods have no energy value. This total is incomplete.")
                    .font(Theme.font(13)).foregroundStyle(Theme.yellow)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Each macro keeps one colour, always beside its name.
    private static func color(_ macro: String) -> Color {
        switch macro {
        case "Protein": Theme.heart
        case "Fat": Theme.body
        case "Fibre", "Fiber": Theme.recovery
        default: Theme.food
        }
    }

    @ViewBuilder
    func macroStrip(_ model: FoodModel) -> some View {
        SideBySide(spacing: 14, from: .xxLarge) {
            ForEach(Array(model.macros.prefix(3)), id: \.name) { macro in
                VStack(alignment: .leading, spacing: 6) {
                    Text(macro.name).font(.caption).foregroundStyle(Theme.text2)
                    Text(macro.known ? "\(macro.amount) g" + (macro.complete ? "" : " · partial") : macro.amount).font(.subheadline.bold())
                    if let target = macro.goal, target > 0 {
                        ProgressView(value: min(1, max(0, macro.eaten / target))).tint(Self.color(macro.name))
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    func nutrients(_ model: FoodModel) -> some View {
        Panel("Daily nutrients", footer: model.summary) {
            ForEach(model.macros, id: \.name) { macro in
                VStack(alignment: .leading, spacing: 6) {
                    SideBySide(spacing: 6) {
                        Text(macro.name).font(Theme.font(15, weight: .medium))
                        SideGap()
                        Text("\(macro.amount)\(macro.goal.map { " / \(Format.number($0))" } ?? "")\(macro.known || macro.goal != nil ? " g" : "")")
                            .font(Theme.number(15)).foregroundStyle(Theme.text2)
                    }
                    if let target = macro.goal, target > 0 {
                        ProgressView(value: min(1, max(0, macro.eaten / target))).tint(Self.color(macro.name))
                    }
                    if !macro.complete { Text(macro.known ? "Partial total" : "Not given by any food logged").font(.caption).foregroundStyle(Theme.yellow) }
                }
                .padding(.vertical, 8)
            }
        }
    }

    func bankCard(_ bank: FoodModel.Bank) -> some View {
        Panel("Calorie bank", trailing: bank.since) {
            RowView(item: RowItem(bank.saved.label, sub: bank.saved.sub, value: bank.saved.value))
            if bank.choice != nil {
                Button("Preview your budget") { previewBank = true }
            }
            Rectangle().fill(Theme.line).frame(height: 1)
            RowView(item: RowItem(bank.today.label, sub: bank.today.sub, value: bank.today.value, emphasised: true))
        }
    }

    func bank(_ bank: FoodModel.Bank) -> some View {
        Panel("This week's calories", trailing: bank.range) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(units.energyText(bank.weekLeft)).font(Theme.number(26, weight: .bold))
                Text("\(units.energyName) left this week").font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                        .foregroundStyle(Theme.food.opacity(0.18))
                }
                BarMark(x: .value("Day", bar.label), yStart: .value("kcal", 0), yEnd: .value("kcal", eaten), width: .ratio(0.64))
                    .cornerRadius(3)
                    .foregroundStyle((eaten > bank.goal ? Theme.yellow : Theme.food).opacity(bar.isToday ? 0.55 : 1))
            }
            RuleMark(y: .value("Goal", bank.goal))
                .foregroundStyle(Theme.text2)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("goal \(units.energyText(bank.goal))").font(.system(size: 11)).foregroundStyle(Theme.text2)
                }
            if let bar = bank.bars.first(where: { $0.label == chosenBar }), let eaten = bar.eaten {
                readingRule(x: bar.label, ChartBubble(value: units.energyText(eaten), unit: units.energyName, when: bar.label))
            }
        }
        .chartXSelection(value: $chosenBar)
        .sensoryFeedback(.selection, trigger: chosenBar)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.system(size: 11)).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 120)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityLabel("Calories each day this week against the goal")
    }
}
