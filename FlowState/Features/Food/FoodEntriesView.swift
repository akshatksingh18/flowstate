import SwiftUI

/// A meal's or saved-meal group's logged items, each opening its amount to edit or delete.
struct FoodEntriesView: View {
    let data: ScreenData
    let title: String
    let entries: [FoodEntry]
    let day: Day
    let left: (kcal: Double?, protein: Double?)
    let onDone: () -> Void

    var body: some View {
        List {
            ForEach(entries, id: \.id) { entry in
                NavigationLink(value: entry) {
                    RowView(item: RowItem(entry.name, sub: entry.group.isEmpty ? FoodModel.amount(entry.amount, entry.unit)
                                              : "\(entry.group) · \(FoodModel.amount(entry.amount, entry.unit))",
                                          value: entry.nutrients.energy.map { data.preferences.units.energyText($0) } ?? "—",
                                          unit: data.preferences.units.energyName))
                }
                .listRowInsets(RowView.listInsets)
                .listRowBackground(Theme.surface)
            }
        }
        .flowPage()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: FoodEntry.self) { entry in
            FoodAmountView(data: data, mode: .edit(entry), day: day, left: left, onDone: onDone)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Done", action: onDone) }
        }
    }
}
