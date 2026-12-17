import Charts
import SwiftUI

/// The Food tab's day ring with its macros; under This week the Calorie bank card (what's banked since the
/// week's first day, today's choice to share it or use it all, and what today can eat), then the week's
/// calories with their chart.
extension FoodView {
    func top(_ model: FoodModel) -> some View {
        let left = model.goal.map { $0 - model.eaten }
        return SideBySide(spacing: 16, from: .xxLarge) {
            ScoreRing(fraction: model.goal.map { $0 > 0 ? model.eaten / $0 : 0 } ?? 0, color: Theme.food, size: 104,
                      text: units.energyText(left.map { abs($0) } ?? model.eaten),
                      sub: left.map { $0 >= 0 ? "left of goal" : "over goal" } ?? "\(units.energyName) eaten")
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                ForEach(model.macros.indices, id: \.self) { index in
                    let macro = model.macros[index]
                    GridRow {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(macro.name).font(Theme.font(13))
                            Text("\(Format.number(macro.eaten))\(macro.goal.map { " / \(Format.number($0))" } ?? "") g")
                                .font(Theme.number(11.5, weight: .regular)).foregroundStyle(Theme.text2)
                        }
                        MeterBar(fraction: macro.goal.map { $0 > 0 ? macro.eaten / $0 : 0 } ?? 0, color: Theme.food, width: 96, height: 6)
                    }
                }
            }
        }
    }

    func bankCard(_ bank: FoodModel.Bank, choose: @escaping (Bool) -> Void) -> some View {
        Panel("Calorie bank", trailing: bank.since) {
            RowView(item: RowItem(bank.saved.label, sub: bank.saved.sub, value: bank.saved.value))
            if let choice = bank.choice {
                Rectangle().fill(Theme.line).frame(height: 1)
                Picker("Use what's banked", selection: Binding(get: { choice.allToday }, set: choose)) {
                    Text("Over \(choice.daysLeft) days").tag(false)
                    Text("All today").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 10)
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
