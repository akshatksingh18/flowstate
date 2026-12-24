import SwiftUI

/// Deletes a saved food, or a recipe with its food, after asking. What was logged stays.
struct DeleteFoodSection: View {
    let data: ScreenData
    let food: Food
    /// "food" or "recipe".
    let kind: String
    let onDeleted: () -> Void

    @State private var asking = false

    var body: some View {
        Section {
            Button("Delete \(kind)", role: .destructive) { asking = true }
                .foregroundStyle(Theme.red)
                .confirmationDialog("Delete \(food.name)?", isPresented: $asking, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        if data.deleteFood(food.id) { onDeleted() } else { Haptics.refused() }
                    }
                } message: {
                    Text("It leaves My foods. What you already logged stays.")
                }
        }
        .listRowBackground(Theme.surface)
    }
}
