import SwiftUI

/// Logs a saved meal: its foods at their saved amounts, into a meal and day; can also delete it.
struct SavedMealLogView: View {
    let data: ScreenData
    let meal: SavedMeal
    let foods: [Food]
    let onDone: () -> Void

    @State private var slot: MealSlot
    @State private var day: Day
    @State private var confirmDelete = false

    init(data: ScreenData, meal: SavedMeal, foods: [Food], day: Day, slot: MealSlot? = nil, onDone: @escaping () -> Void) {
        self.data = data
        self.meal = meal
        self.foods = foods
        self.onDone = onDone
        _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
        _day = State(initialValue: day)
    }

    var body: some View {
        Form {
            Section(meal.name) {
                ForEach(meal.items.indices, id: \.self) { index in
                    let item = meal.items[index]
                    if let food = foods.first(where: { $0.id == item.foodID }) {
                        RowView(item: RowItem(food.name, sub: FoodModel.amount(item.amount, food.unit),
                                              value: food.nutrients(amount: item.amount).energy.map { data.preferences.units.energyText($0) } ?? "—",
                                              unit: data.preferences.units.energyName))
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
                    if data.log(meal, slot: slot, on: day) {
                        Haptics.saved()
                        onDone()
                    }
                } label: {
                    Text(FoodModel.addTitle(slot)).font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity)
                }
                Button("Delete saved meal", role: .destructive) { confirmDelete = true }.frame(maxWidth: .infinity)
            } footer: {
                Text("Logged meals already in the diary stay as they are.").foregroundStyle(Theme.text2)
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
}
