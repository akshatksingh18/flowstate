import SwiftUI

/// How much of a dish was eaten: portions, or grams of a weighed one, and the meal it goes into.
struct RecipePortionView: View {
    let data: ScreenData
    let recipe: Recipe
    let day: Day
    /// The day's kcal and protein left before this.
    let left: (kcal: Double?, protein: Double?)
    let onEdit: () -> Void
    let onCookAgain: () -> Void
    let onDeleted: () -> Void
    let onDone: () -> Void

    @State private var slot: MealSlot
    @State private var byGrams = false
    @State private var portions = "1"
    @State private var grams: String

    init(data: ScreenData, recipe: Recipe, day: Day, slot: MealSlot? = nil, left: (kcal: Double?, protein: Double?),
         onEdit: @escaping () -> Void, onCookAgain: @escaping () -> Void, onDeleted: @escaping () -> Void, onDone: @escaping () -> Void) {
        self.data = data
        self.recipe = recipe
        self.day = day
        self.left = left
        self.onEdit = onEdit
        self.onCookAgain = onCookAgain
        self.onDeleted = onDeleted
        self.onDone = onDone
        _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
        _grams = State(initialValue: AmountField.typed((recipe.portionGrams ?? 0).rounded()))
    }

    var body: some View {
        Form {
            Section {
                if recipe.portionGrams != nil {
                    Picker("Measured in", selection: $byGrams) {
                        Text("Portions").tag(false)
                        Text("Grams").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: byGrams) {
                        guard let same = RecipeModel.converted(byGrams ? portions : grams, toGrams: byGrams, portion: recipe.portionAmount) else { return }
                        if byGrams { grams = same } else { portions = same }
                    }
                }
                if byGrams {
                    AmountField(text: $grams, unitName: "g", picks: [])
                } else {
                    AmountField(text: $portions, unitName: portions == "1" ? "portion" : "portions", picks: RecipeModel.picks(recipe))
                }
            } header: {
                Text(RecipeModel.sub(recipe)).textCase(nil)
            } footer: {
                if amount == nil { Text("Type an amount above zero.").foregroundStyle(Theme.red) }
            }
            .listRowBackground(Theme.surface)

            Section {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(adds.energy.map { units.energyText($0) } ?? "—").font(Theme.number(34, weight: .bold))
                    Text(units.energyName).font(Theme.font(14)).foregroundStyle(Theme.text2)
                    Spacer(minLength: 8)
                    if let detail { Text(detail).font(Theme.font(14)).foregroundStyle(Theme.text2) }
                }
                .accessibilityElement(children: .combine)
                Picker("Meal", selection: $slot) {
                    ForEach(MealSlot.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Button(action: log) {
                    Text("Log to \(slot.title.lowercased())").font(Theme.font(16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(Theme.page)
                .disabled(amount == nil)
            } footer: {
                if let line = FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: adds, isToday: day == Day(.now), units: units) {
                    Text(line).foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                Button("Edit recipe", action: onEdit)
                Button("Cook it again", action: onCookAgain)
            }
            .listRowBackground(Theme.surface)

            DeleteFoodSection(data: data, food: recipe.food, kind: "recipe", onDeleted: onDeleted)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle(recipe.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var units: Units { data.preferences.units }

    /// In the food's unit.
    private var amount: Double? {
        let typed = FoodForm.number(byGrams ? grams : portions)
        guard let typed, typed > 0 else { return nil }
        return byGrams ? typed : typed * recipe.portionAmount
    }

    private var adds: Nutrients {
        amount.map { recipe.food.nutrients(amount: $0) } ?? Nutrients()
    }

    /// "41 g protein · 280 g".
    private var detail: String? {
        var parts: [String] = []
        if let protein = adds.protein { parts.append("\(Format.number(protein)) g protein") }
        if recipe.unit == .gram, !byGrams, let amount { parts.append("\(Format.number(amount)) g") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func log() {
        guard let amount else { return }
        if data.log(recipe.food, amount: amount, slot: slot, on: day) {
            Haptics.saved()
            onDone()
        } else {
            Haptics.refused()
        }
    }
}
