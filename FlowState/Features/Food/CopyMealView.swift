import SwiftUI

struct BusyMealPicker: View {
    let data: ScreenData
    let day: Day
    let done: ([FoodEntry]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var meals: [FoodPicker.PastMeal] = []

    var body: some View {
        NavigationStack {
            List {
                if meals.isEmpty { Text("Recent meals will appear here after you log them.") }
                ForEach(meals.indices, id: \.self) { index in
                    let meal = meals[index]
                    if let slot = meal.entries.first?.slot {
                        NavigationLink {
                            RepeatReview(data: data, request: RepeatRequest(entries: meal.entries, day: day, slot: slot), done: done)
                        } label: {
                            let names = meal.entries.prefix(3).map(\.name).joined(separator: ", ")
                            RowView(item: RowItem(slot.title + " · " + Format.shortDate(meal.day),
                                                  sub: names + (meal.entries.count > 3 ? "…" : "")))
                        }
                    }
                }
            }.flowPage().navigationTitle("Repeat a meal")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                .task {
                    let recent = data.pastMeals(before: day)
                    meals = MealSlot.allCases.flatMap { Array((recent[$0] ?? []).prefix(3)) }.sorted { $0.day > $1.day }
                }
        }
    }
}

/// Choose a meal, then review before saving.
struct CopyMealView: View {
    let data: ScreenData
    let slot: MealSlot
    let day: Day
    let past: [FoodPicker.PastMeal]
    let done: ([FoodEntry]) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(past, id: \.day) { meal in
                        NavigationLink {
                            RepeatReview(data: data, request: RepeatRequest(entries: meal.entries, day: day, slot: slot)) {
                                done($0)
                                dismiss()
                            }
                        } label: {
                            RowView(item: RowItem(Format.dayTitle(meal.day, today: Day(.now)),
                                                  sub: meal.entries.map(\.name).joined(separator: ", "),
                                                  value: data.preferences.quiet ? nil : energy(meal), unit: data.preferences.quiet ? nil : data.preferences.units.energyName))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .listRowBackground(Theme.surface)
                    }
                } footer: {
                    Text("Choose a meal to review its portions.").foregroundStyle(Theme.text2)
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
