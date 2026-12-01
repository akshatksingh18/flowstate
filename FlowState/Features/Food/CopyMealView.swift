import SwiftUI

/// The recent days that have food in a meal; tapping one copies it into the day on the Food page.
struct CopyMealView: View {
    let data: ScreenData
    let slot: MealSlot
    let day: Day
    let past: [FoodPicker.PastMeal]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(past, id: \.day) { meal in
                        Button {
                            if data.copy(meal.entries, to: slot, on: day) {
                                Haptics.saved()
                                dismiss()
                            } else {
                                Haptics.refused()
                            }
                        } label: {
                            RowView(item: RowItem(FoodModel.title(meal.day, today: Day(.now), calendar: .current),
                                                  sub: meal.entries.map(\.name).joined(separator: ", "),
                                                  value: energy(meal), unit: data.preferences.units.energyName))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .listRowBackground(Theme.surface)
                    }
                } footer: {
                    Text("Tap a day to add its foods at the same amounts. Nothing already logged changes.").foregroundStyle(Theme.text2)
                }
                if let error = data.error {
                    Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
                }
            }
            .flowPage()
            .navigationTitle("Copy \(slot.title.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func energy(_ meal: FoodPicker.PastMeal) -> String {
        NutrientTotals(meal.entries.map(\.nutrients)).total.energy.map { data.preferences.units.energyText($0) } ?? "—"
    }
}
