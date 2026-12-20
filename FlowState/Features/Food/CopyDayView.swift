import SwiftUI

/// Choose a day to review all meals together.
struct CopyDayView: View {
    let data: ScreenData
    let past: [FoodPicker.PastDay]
    let destination: Day
    let done: ([FoodEntry]) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(past, id: \.day) { day in
                        NavigationLink {
                            RepeatReview(data: data, request: RepeatRequest(entries: day.entries, day: destination, slot: nil)) {
                                done($0)
                                dismiss()
                            }
                        } label: {
                            RowView(item: RowItem(Format.dayTitle(day.day, today: Day(.now)), sub: FoodModel.mealNames(day.entries),
                                                  value: data.preferences.quiet ? nil : energy(day), unit: data.preferences.quiet ? nil : data.preferences.units.energyName))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .listRowBackground(Theme.surface)
                    }
                } footer: {
                    Text("Choose a day to review its meals.").foregroundStyle(Theme.text2)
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
