import SwiftUI

/// Reviews a saved meal, allowing today's portions to change without editing the saved meal.
struct SavedMealLogView: View {
    let data: ScreenData
    let meal: SavedMeal
    let foods: [Food]
    let onDone: () -> Void

    @State private var slot: MealSlot
    @State private var day: Day
    @State private var amounts: [String]
    @State private var confirmDelete = false

    init(data: ScreenData, meal: SavedMeal, foods: [Food], day: Day, slot: MealSlot? = nil, onDone: @escaping () -> Void) {
        self.data = data
        self.meal = meal
        self.foods = foods
        self.onDone = onDone
        _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
        _day = State(initialValue: day)
        _amounts = State(initialValue: meal.items.map { FoodForm.amountText($0.amount) })
    }

    var body: some View {
        Form {
            Section(meal.name) {
                ForEach(meal.items.indices, id: \.self) { index in
                    let item = meal.items[index]
                    if let food = foods.first(where: { $0.id == item.foodID }) {
                        VStack(alignment: .leading, spacing: 8) {
                            RowView(item: RowItem(food.name,
                                                  value: portion(at: index).flatMap { food.nutrients(amount: $0).energy }
                                                    .map { data.preferences.units.energyText($0) } ?? "—",
                                                  unit: data.preferences.units.energyName))
                            HStack {
                                TextField("Amount", text: $amounts[index])
                                    .accessibilityLabel("Amount of \(food.name)")
                                    .keyboardType(.decimalPad)
                                    .font(Theme.number(19))
                                Text(FoodModel.unitName(food.unit)).foregroundStyle(Theme.text2)
                            }
                        }
                    } else {
                        RowView(item: RowItem("A deleted food", sub: "No longer in My foods; logging this meal fails until it's removed"))
                    }
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                Picker("Meal", selection: $slot) {
                    ForEach(MealSlot.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Day", selection: Binding(get: { day.start() }, set: { day = Day($0) }), in: ...Date.now,
                           displayedComponents: .date)
            }
            .listRowBackground(Theme.surface)

            Section {
                Button {
                    guard let adjusted else { return }
                    if data.log(adjusted, slot: slot, on: day) {
                        Haptics.saved()
                        onDone()
                    }
                } label: {
                    Text(FoodModel.addTitle(slot)).font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).tint(Theme.accent).foregroundStyle(Theme.page)
                .disabled(adjusted == nil)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text("Amounts apply only to this log. Your saved meal stays the same.").foregroundStyle(Theme.text2)
            }

            Section {
                Button("Delete saved meal", role: .destructive) { confirmDelete = true }
                    .foregroundStyle(Theme.red).frame(maxWidth: .infinity)
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle("Saved meal")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete the saved meal \(meal.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                data.deleteMeal(meal.id)
                onDone()
            }
        }
    }

    private func portion(at index: Int) -> Double? {
        let original = meal.items[index].amount
        if amounts[index] == FoodForm.amountText(original), original.isFinite, original > 0 { return original }
        return FoodForm.number(amounts[index]).flatMap { $0 > 0 ? $0 : nil }
    }

    private var adjusted: SavedMeal? {
        var copy = meal
        for index in meal.items.indices {
            guard let value = portion(at: index), foods.contains(where: { $0.id == meal.items[index].foodID }) else { return nil }
            copy.items[index].amount = value
        }
        return copy.items.isEmpty ? nil : copy
    }
}
