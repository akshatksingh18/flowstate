import SwiftUI

/// One food of a typed sentence: its amount, and the food it stands for.
struct MealItemView: View {
    let item: MealSentence.Item
    let choices: FoodPicker.Choices
    let units: Units
    let setAmount: (Double) -> Void
    let setFood: (Food) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var search = ""

    init(item: MealSentence.Item, choices: FoodPicker.Choices, units: Units, setAmount: @escaping (Double) -> Void,
         setFood: @escaping (Food) -> Void) {
        self.item = item
        self.choices = choices
        self.units = units
        self.setAmount = setAmount
        self.setFood = setFood
        if case .food(_, let amount, _)? = item.found {
            _text = State(initialValue: AmountField.typed(amount))
        } else {
            _text = State(initialValue: "")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let food {
                    Section {
                        AmountField(text: $text, unitName: FoodModel.unitName(food.unit, count: FoodForm.number(text)),
                                    picks: AmountField.picks(food, last: choices.lastAmounts[food.id]))
                    } header: {
                        Text(food.name)
                    } footer: {
                        Text(adds(food)).foregroundStyle(Theme.text2)
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    TextField("Search your foods", text: $search).autocorrectionDisabled()
                    ForEach(others, id: \.id) { food in
                        Button {
                            setFood(food)
                            dismiss()
                        } label: {
                            Text(food.name).foregroundStyle(Theme.text).frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(food == nil ? "Which food is this?" : "Another food")
                } footer: {
                    Text("“\(item.name)” means the food you pick from then on.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }
            .flowPage()
            .navigationTitle("“\(item.name)”")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if food != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            if let amount { setAmount(amount) }
                            dismiss()
                        }
                        .disabled(amount == nil)
                    }
                }
            }
        }
    }

    private var food: Food? {
        if case .food(let food, _, _)? = item.found { return food }
        return nil
    }

    private var amount: Double? {
        FoodForm.number(text).flatMap { $0 > 0 ? $0 : nil }
    }

    private func adds(_ food: Food) -> String {
        guard let amount else { return "Type an amount above zero." }
        let nutrients = food.nutrients(amount: amount)
        return nutrients.energy.map { "\(units.energyText($0)) \(units.energyName)" } ?? "Calories unknown"
    }

    /// The foods closest by name, else the recent ones; everything that matches a search.
    private var others: [Food] {
        guard search.isEmpty else {
            return choices.foods.filter { $0.id != food?.id && FoodPicker.matches(search, $0.name, $0.brand, $0.category) }
        }
        let likely = item.options.filter { $0.id != food?.id }
        return likely.isEmpty ? choices.recent.map(\.food).filter { $0.id != food?.id } : likely
    }
}
