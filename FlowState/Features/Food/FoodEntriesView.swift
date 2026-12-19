import SwiftUI

/// A meal's or saved-meal group's logged items, each opening its amount to edit or delete.
struct FoodEntriesView: View {
    let data: ScreenData
    let title: String
    let entries: [FoodEntry]
    let day: Day
    let left: (kcal: Double?, protein: Double?)
    let onDone: () -> Void
    @State private var factor = 1.0

    var body: some View {
        List {
            if entries.count > 1 {
                Section("All portions") {
                    Picker("Multiply amounts", selection: $factor) {
                        ForEach([0.5, 1.0, 1.5, 2.0], id: \.self) { value in
                            Text(FoodForm.text(value) + "×").tag(value)
                        }
                    }.pickerStyle(.segmented)
                    if factor != 1 {
                        Button("Apply to \(entries.count) items") {
                            if data.scaleMeal(entries, by: factor) { Haptics.saved(); onDone() }
                        }
                    }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }
                .listRowBackground(Theme.surface)
            }
            ForEach(entries, id: \.id) { entry in
                NavigationLink(value: entry) {
                    RowView(item: RowItem(entry.name, sub: entry.group.isEmpty ? FoodModel.amount(entry)
                                              : "\(entry.group) · \(FoodModel.amount(entry))",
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
