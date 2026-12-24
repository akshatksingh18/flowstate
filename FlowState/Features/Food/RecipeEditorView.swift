import SwiftUI

/// A dish: what goes in, typed as one sentence, and what comes out, by the pot's weight or by
/// portions. Saving it makes it one of My foods.
struct RecipeEditorView: View {
    private struct Line: Identifiable {
        let id = UUID()
        var ingredient: Recipe.Ingredient
        var text: String

        init(_ ingredient: Recipe.Ingredient) {
            self.ingredient = ingredient
            text = AmountField.typed(ingredient.amount)
        }

        /// With the amount as typed; the last readable one while the field is blank.
        var current: Recipe.Ingredient {
            guard let amount = FoodForm.number(text), amount > 0 else { return ingredient }
            return ingredient.with(amount: amount)
        }
    }

    let data: ScreenData
    /// The recipe edited or cooked again; nil for a new one.
    let recipe: Recipe?
    let again: Bool
    let onSaved: (Recipe) -> Void

    @State private var name: String
    @State private var lines: [Line]
    @State private var typed = ""
    @State private var answers: [String: MealSentence.Answer] = [:]
    @State private var naming: MealSentence.Item?
    @State private var choosing: MealSentence.Item?
    @State private var choices = FoodPicker.Choices.empty
    @State private var isWeighed: Bool
    @State private var withPot: String
    @State private var pot: String
    /// The empty pot's weight came from the last dish.
    @State private var isRemembered = false
    @State private var portions: Int
    @State private var tried = false
    @FocusState private var typing: Bool

    init(data: ScreenData, recipe: Recipe?, again: Bool, onSaved: @escaping (Recipe) -> Void) {
        self.data = data
        self.recipe = recipe
        self.again = again
        self.onSaved = onSaved
        _name = State(initialValue: recipe?.name ?? "")
        _lines = State(initialValue: (recipe?.ingredients ?? []).map { Line($0) })
        _isWeighed = State(initialValue: recipe.map { $0.withPot != nil } ?? true)
        _withPot = State(initialValue: again ? "" : FoodForm.text(recipe?.withPot))
        _pot = State(initialValue: FoodForm.text(recipe?.pot))
        _portions = State(initialValue: recipe?.portions ?? 4)
    }

    var body: some View {
        Form {
            Section {
                TextField("Name, like Chili", text: $name).font(Theme.font(17, weight: .semibold))
            }
            .listRowBackground(Theme.surface)
            goesIn
            comesOut
            saveSection
        }
        .scrollDismissesKeyboard(.immediately)
        .flowPage()
        .keepsTyping(filledIn)
        .navigationTitle(recipe == nil ? "New recipe" : again ? "Cook it again" : "Edit recipe")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: data.revision) { load() }
        .sheet(item: $choosing) { item in
            MealItemView(item: item, choices: choices, units: units, setAmount: { _ in },
                         setFood: { data.remember(item.key, as: $0) })
        }
        .sheet(item: $naming) { item in
            NavigationStack {
                FoodEditorView(data: data, draft: Food(name: MealSentenceModel.draftName(item), nutrientsPerBase: Nutrients()),
                               lookup: .manual) { saved in
                    data.remember(item.key, as: saved)
                    naming = nil
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { naming = nil } }
                }
            }
        }
    }

    /// Everything the form would lose, as text; the pot's weight counts only once typed.
    private var filledIn: [String] {
        var parts: [String] = [name, typed, withPot, isRemembered ? "" : pot, String(portions)]
        for line in lines { parts += [line.ingredient.name, line.text] }
        return parts
    }

    // MARK: Goes in

    private var goesIn: some View {
        Section {
            ForEach($lines) { $line in ingredientRow($line) }
            TextField(lines.isEmpty ? "500 g mince, 240 g beans, 1 onion" : "Add more", text: $typed, axis: .vertical)
                .lineLimit(1...4)
                .focused($typing)
                .autocorrectionDisabled()
                .listRowBackground(Theme.surface)
                .onChange(of: typed) {
                    guard typed.hasSuffix("\n") else { return }
                    typed.removeLast()
                    addTyped()
                }
            if let reading {
                MealSentenceRows(reading: reading, units: units, pick: { item, food in data.remember(item.key, as: food) },
                                 choose: { choosing = $0 }, newFood: { naming = $0 }, leaveOut: { leaveOut($0) })
                if reading.isReady {
                    Button(action: addTyped) {
                        Label("Add \(reading.items.count)", systemImage: "plus").frame(minHeight: 32)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
        } header: {
            HStack {
                Text("Goes in")
                Spacer()
                if let energy = draft.total.energy, !lines.isEmpty { Text("\(units.energyText(energy)) \(units.energyName)").textCase(nil) }
            }
        } footer: {
            Text("Type them in one line, with commas between. Weigh before cooking.").foregroundStyle(Theme.text2)
        }
    }

    private func ingredientRow(_ line: Binding<Line>) -> some View {
        let current = line.wrappedValue.current
        return SideBySide(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(current.name).font(Theme.font(15))
                Text(current.nutrients.energy.map { "\(units.energyText($0)) \(units.energyName)" } ?? "Calories unknown")
                    .font(Theme.font(12.5)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                TextField("Amount", text: line.text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(Theme.number(15))
                    .frame(minWidth: 64)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(minHeight: 36)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                    .accessibilityLabel("\(current.name) amount")
                Text(FoodModel.unitName(current.unit)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    .frame(minWidth: 18, alignment: .leading)
            }
        }
        .swipeActions {
            Button("Remove", role: .destructive) { lines.removeAll { $0.id == line.wrappedValue.id } }.tint(.red)
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Comes out

    private var comesOut: some View {
        Section {
            Picker("Amount", selection: $isWeighed) {
                Text("Weigh it").tag(true)
                Text("Just portions").tag(false)
            }
            .pickerStyle(.segmented)
            if isWeighed {
                weight("On the scale", sub: "Cooked, with the pot", text: $withPot)
                weight("Empty pot", sub: isRemembered ? "Remembered" : "0 if you weigh without it", text: $pot)
                HStack {
                    Text("Cooked food")
                    Spacer()
                    Text(draft.cooked.map { "\(Format.number($0)) g" } ?? "—").font(Theme.number(15))
                }
                .accessibilityElement(children: .combine)
            }
            SideBySide(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Portions")
                    if let grams = draft.portionGrams {
                        Text("About \(Format.number(grams)) g each").font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    StepButton(symbol: "minus", name: "Fewer portions") { portions = max(1, portions - 1) }
                    Text("\(portions)").font(Theme.number(17, weight: .bold)).frame(minWidth: 32)
                    StepButton(symbol: "plus", name: "More portions") { portions = min(Recipe.portionLimit, portions + 1) }
                }
            }
        } header: {
            Text("Comes out")
        } footer: {
            if let result { Text(result).foregroundStyle(Theme.text) }
        }
        .listRowBackground(Theme.surface)
    }

    private func weight(_ title: String, sub: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(sub).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
            }
            TextField("—", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(Theme.number(17, weight: .bold))
                .accessibilityLabel(title)
            Text("g").foregroundStyle(Theme.text2)
        }
    }

    /// Nil until there is something in it and, when weighed, its weight.
    private var result: String? {
        guard !lines.isEmpty, !isWeighed || draft.cooked != nil else { return nil }
        return RecipeModel.result(draft, units: units)
    }

    // MARK: Saving

    private var saveSection: some View {
        Section {
            Button(action: save) {
                Text("Save recipe").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(Theme.page)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            if tried, let problem {
                Text(problem).foregroundStyle(Theme.red)
            } else if let error = data.error {
                Text(error).foregroundStyle(Theme.red)
            } else if recipe != nil {
                Text("Portions already logged never change.").foregroundStyle(Theme.text2)
            }
        }
    }

    private var units: Units { data.preferences.units }

    private var reading: MealSentence.Reading? {
        guard !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return MealSentence.read(typed, choices, answers: answers, always: true)
    }

    private var problem: String? {
        RecipeModel.problem(name: name, ingredients: lines.count, isWeighed: isWeighed, cooked: draft.cooked,
                            isAsking: reading?.question != nil)
    }

    /// The recipe as the form has it.
    private var draft: Recipe {
        let base = again ? recipe?.cookedAgain(now: .now) : recipe
        var draft = base ?? Recipe(id: UUID(), foodID: UUID(), name: name, ingredients: [], portions: portions, cookedAt: .now, taken: 0)
        draft.name = name
        draft.ingredients = lines.map(\.current)
        draft.portions = portions
        draft.withPot = isWeighed ? FoodForm.number(withPot) : nil
        draft.pot = isWeighed ? FoodForm.number(pot) : draft.pot
        return draft
    }

    private func load() {
        var fresh = data.foodChoices(on: Day(.now), slot: FoodPicker.slot(at: .now))
        // A dish can't go into itself.
        if let own = recipe?.foodID {
            fresh.foods.removeAll { $0.id == own }
            fresh.recent.removeAll { $0.food.id == own }
        }
        choices = fresh
        if pot.isEmpty, recipe == nil, !isRemembered, let last = data.lastPot() {
            pot = FoodForm.text(last)
            isRemembered = true
        }
    }

    private func leaveOut(_ item: MealSentence.Item) {
        answers[item.id] = MealSentence.Answer(leftOut: true)
    }

    private func addTyped() {
        guard let reading, reading.isReady else { return }
        for item in reading.items {
            switch item.found {
            case .food(let food, let amount, _):
                lines.append(Line(Recipe.Ingredient(food, amount: amount)))
            case .meal(let choice, let times):
                for part in choice.meal.items {
                    guard let food = choices.foods.first(where: { $0.id == part.foodID }) else { continue }
                    lines.append(Line(Recipe.Ingredient(food, amount: part.amount * times)))
                }
            case nil:
                break
            }
        }
        typed = ""
        answers = [:]
        Haptics.tick()
    }

    private func save() {
        addTyped()
        guard problem == nil, let saved = data.save(draft) else {
            tried = true
            Haptics.refused()
            return
        }
        Haptics.saved()
        onSaved(saved)
    }
}
