import SwiftUI

/// The recent days with food; tapping one copies every meal of it into the day on the Food page.
struct CopyDayView: View {
    let data: ScreenData
    let past: [FoodPicker.PastDay]
    /// Copies the day; false when it failed.
    let copy: (FoodPicker.PastDay) -> Bool

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(past, id: \.day) { day in
                        Button { if copy(day) { dismiss() } } label: {
                            RowView(item: RowItem(Format.dayTitle(day.day, today: Day(.now)), sub: FoodModel.mealNames(day.entries),
                                                  value: energy(day), unit: data.preferences.units.energyName))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .listRowBackground(Theme.surface)
                    }
                } footer: {
                    Text("Tap a day to copy all its meals at the same amounts.").foregroundStyle(Theme.text2)
                }
                if let error = data.error {
                    Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
                }
            }
            .flowPage()
            .navigationTitle("Copy a day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func energy(_ day: FoodPicker.PastDay) -> String {
        day.nutrients.energy.map { data.preferences.units.energyText($0) } ?? "—"
    }
}
