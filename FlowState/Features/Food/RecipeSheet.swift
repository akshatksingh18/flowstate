import SwiftUI

/// A dish opened from the fridge: its portions, and its recipe behind Edit and Cook it again.
struct RecipeSheet: View {
    private struct Editing: Hashable {
        let recipe: Recipe
        let again: Bool
    }

    let data: ScreenData
    let day: Day
    let left: (kcal: Double?, protein: Double?)

    @Environment(\.dismiss) private var dismiss
    @State private var recipe: Recipe
    @State private var path: [Editing] = []

    init(data: ScreenData, recipe: Recipe, day: Day, left: (kcal: Double?, protein: Double?)) {
        self.data = data
        self.day = day
        self.left = left
        _recipe = State(initialValue: recipe)
    }

    var body: some View {
        NavigationStack(path: $path) {
            RecipePortionView(data: data, recipe: recipe, day: day, left: left,
                              onEdit: { path = [Editing(recipe: recipe, again: false)] },
                              onCookAgain: { path = [Editing(recipe: recipe, again: true)] },
                              onDeleted: { dismiss() },
                              onDone: { dismiss() })
                .id(recipe)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
                .navigationDestination(for: Editing.self) { editing in
                    RecipeEditorView(data: data, recipe: editing.recipe, again: editing.again) { saved in
                        recipe = saved
                        path = []
                    }
                }
        }
    }
}
