import SwiftUI

/// Asks for a name and saves a logged meal under Saved meals. A meal that can't be saved says why
/// here, so the reason doesn't follow you onto other pages.
struct SaveMealPrompt: ViewModifier {
    let data: ScreenData
    @Binding var meal: FoodModel.Meal?
    @State private var name = ""
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .onChange(of: meal?.title) { if let meal { name = meal.title } }
            .alert("Save \(meal?.title ?? "") as a meal", isPresented: Binding(
                get: { meal != nil }, set: { if !$0 { meal = nil } }
            )) {
                TextField("Name", text: $name)
                Button("Save") {
                    if let meal {
                        if data.saveMeal(name: name, slot: meal.slot, entries: meal.entries) {
                            Haptics.saved()
                        } else {
                            Haptics.refused()
                            problem = data.takeError()
                        }
                    }
                    meal = nil
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Cancel", role: .cancel) { meal = nil }
            } message: {
                Text("It joins Saved meals with these foods at these amounts. Quick adds and deleted foods are left out.")
            }
            .alert("Meal not saved", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") { problem = nil }
            } message: {
                Text(problem ?? "")
            }
    }
}
