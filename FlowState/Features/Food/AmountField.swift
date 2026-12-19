import SwiftUI

/// An amount to tap.
struct AmountPick: Equatable {
    let label: String
    let sub: String
    /// What it types.
    let amount: Double
}

/// A typed amount in the food's unit, with quick picks under it.
struct AmountField: View {
    @Binding var text: String
    let unitName: String
    let picks: [AmountPick]
    var focusWhenEmpty = false

    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            TextField("Amount", text: $text)
                .keyboardType(.decimalPad)
                .focused($focused)
                .font(Theme.number(22, weight: .bold))
                .onAppear { if focusWhenEmpty && text.isEmpty && !DemoMode.isOn { focused = true } }
            Text(unitName).foregroundStyle(Theme.text2)
        }
        // The line under the row starts at its edge, not under the unit.
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        if !picks.isEmpty {
            HStack(spacing: 8) {
                ForEach(picks.indices, id: \.self) { index in pick(picks[index]) }
            }
        }
    }

    private func pick(_ pick: AmountPick) -> some View {
        let chosen = FoodForm.number(text) == pick.amount
        return Button {
            text = Self.typed(pick.amount)
            focused = false
        } label: {
            VStack(spacing: 1) {
                Text(pick.label).font(Theme.font(12, weight: .semibold))
                if !pick.sub.isEmpty {
                    Text(pick.sub).font(Theme.font(11)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.bordered)
        .tint(chosen ? Theme.accent : Theme.text2)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// Up to two decimals, so a quarter stays one.
    static func typed(_ value: Double, locale: Locale = .current) -> String {
        FoodForm.amountText(value, locale: locale)
    }

    /// The serving, the amount last time, and the amount on the label.
    static func picks(_ food: Food, last: Double?) -> [AmountPick] {
        FoodPicker.quickAmounts(food, last: last).map { value in
            let label: String = if value == food.servingAmount {
                food.servingLabel.isEmpty ? "Serving" : food.servingLabel
            } else {
                value == last ? "Last time" : "On the label"
            }
            return AmountPick(label: label, sub: FoodModel.amount(value, food.unit), amount: value)
        }
    }
}
