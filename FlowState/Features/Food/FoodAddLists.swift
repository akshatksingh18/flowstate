import SwiftUI

/// The add-food sheet's lists: recent and usual foods, My foods, saved meals, offline USDA foods,
/// and the row each uses with its + and count.
extension FoodAddView {
    @ViewBuilder
    var recentSections: some View {
        let usual = recent.filter(\.usual)
        let others = recent.filter { !$0.usual }
        if query.isEmpty, !choices.favorites.isEmpty {
            Section("Favorites") {
                ForEach(choices.favorites, id: \.food.id) { item in foodRow(item.food, amount: item.amount) }
            }
        }
        if query.isEmpty, slot != .snack {
            Section {
                Button { path.append(.fill(slot)) } label: {
                    Label("Fill in your \(slot.title.lowercased())", systemImage: "list.bullet.rectangle")
                }
                .listRowBackground(Theme.surface)
            } footer: {
                Text("The foods you have at \(slot.title.lowercased()) lately, to type each amount and log them together.")
                    .foregroundStyle(Theme.text2)
            }
        }
        if !usual.isEmpty {
            Section(FoodModel.usualTitle(slot)) { recentRows(usual) }
        }
        if !others.isEmpty {
            Section("Recent") { recentRows(others) }
        }
        if query.isEmpty {
            Section {
                quickAddRow
                newFoodRow
                newRecipeRow
            } footer: {
                if recent.isEmpty {
                    Text("Foods you log show up here. Scan a barcode or create a food to get started.").foregroundStyle(Theme.text2)
                } else {
                    Text("Tap a food or + to enter how much you ate. Or type a whole meal, like “2 eggs, toast”.").foregroundStyle(Theme.text2)
                }
            }
        }
    }

    private func recentRows(_ items: [FoodPicker.Recent]) -> some View {
        ForEach(items, id: \.food.id) { item in foodRow(item.food, amount: item.amount) }
    }

    var foodSection: some View {
        Section("My foods") {
            if foods.isEmpty {
                Text(choices.foods.isEmpty ? "Nothing here yet. Scan a barcode or add a food once, and it's here to pick next time."
                    : "Nothing called “\(query)” yet.")
                    .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
            }
            newFoodRow
            if query.isEmpty { newRecipeRow }
            // A search already lists its recent matches above.
            ForEach(foods.filter { food in query.isEmpty || !recent.contains { $0.food.id == food.id } }, id: \.id) { food in
                foodRow(food, amount: FoodPicker.defaultAmount(food, last: choices.lastAmounts[food.id]))
                    .swipeActions {
                        Button("Delete", role: .destructive) { data.deleteFood(food.id) }
                    }
            }
        }
    }

    /// Calories, and macros if known, logged without making a food.
    private var quickAddRow: some View {
        Button { path.append(.quick(nil)) } label: {
            Label("Quick add calories", systemImage: "bolt")
        }
        .listRowBackground(Theme.surface)
    }

    private var newFoodRow: some View {
        Button {
            path.append(.newFood(query.isEmpty ? nil : Food(name: query, nutrientsPerBase: Nutrients()), .manual))
        } label: {
            Label(query.isEmpty ? "New food" : "Add “\(query)” as a new food", systemImage: "plus")
        }
        .listRowBackground(Theme.surface)
    }

    private var newRecipeRow: some View {
        Button { path.append(.recipe(nil, again: false)) } label: { Label("New recipe", systemImage: "frying.pan") }
            .listRowBackground(Theme.surface)
    }

    var mealSection: some View {
        Section("Saved meals") {
            if meals.isEmpty {
                Text(choices.meals.isEmpty ? "None yet. Log a meal, then tap ••• beside it on the Food page to save it for next time."
                    : "No saved meal matches.")
                    .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
            }
            ForEach(meals, id: \.meal.id) { item in
                row(RowItem(item.meal.name, sub: item.meal.items.count == 1 ? "1 item" : "\(item.meal.items.count) items",
                            value: energy(item.nutrients), unit: data.preferences.units.energyName),
                    times: added.times(item.meal), open: .meal(item.meal))
            }
        }
    }

    private func foodRow(_ food: Food, amount: Double) -> some View {
        let recipe = choices.recipe(food)
        let reference = FoodPicker.labelAmount(food)
        let portion = recipe.map { RecipeModel.oneLine($0) } ?? servingLine(food, amount: reference)
        let brand = food.source == .usda ? "USDA" : food.brand
        let sub = brand.isEmpty ? portion : "\(brand) · \(portion)"
        return row(RowItem(food.name, sub: food.isFavorite ? "★ \(sub)" : sub,
                           value: energy(food.nutrients(amount: recipe == nil ? reference : amount)),
                           unit: data.preferences.units.energyName),
                   times: added.times(food), open: recipe.map { Route.portion($0) } ?? .amount(food))
        .swipeActions(edge: .leading) {
            Button {
                if data.setFavorite(food, !food.isFavorite) { Haptics.tick() } else { Haptics.refused() }
            } label: {
                Label(food.isFavorite ? "Unstar" : "Favorite", systemImage: food.isFavorite ? "star.slash" : "star")
            }
            .tint(Theme.yellow)
        }
    }

    private func servingLine(_ food: Food, amount: Double) -> String {
        let base = FoodModel.amount(amount, food.unit)
        if !food.servingLabel.isEmpty, food.servingAmount != nil {
            return food.servingLabel == base ? base : "\(food.servingLabel) · \(base)"
        }
        if food.servingAmount != nil { return "Serving · \(base)" }
        if let own = food.ownUnits.first { return "\(own.count(1)) · \(base)" }
        return "Per \(base)"
    }

    /// USDA's foods matching the search, stored on the phone. Picking one copies it into My foods.
    @ViewBuilder
    var usdaSection: some View {
        let found = USDAFoods.search(query, excluding: Set(choices.foods.map(\.name)))
        if !found.isEmpty {
            Section {
                ForEach(found) { item in
                    Button { copy(item) } label: {
                        RowView(item: RowItem(item.name, sub: "USDA · per 100 g", value: energy(item.nutrients),
                                              unit: data.preferences.units.energyName))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(RowView.listInsets)
                    .accessibilityHint("Adds it to My foods and opens the amount")
                }
                .listRowBackground(Theme.surface)
            } header: {
                Text("USDA")
            } footer: {
                Text(USDAFoods.attribution).foregroundStyle(Theme.text2)
            }
        } else if let problem = USDAFoods.problem {
            Section {
                Text(problem).font(.caption).foregroundStyle(Theme.red)
            }
            .listRowBackground(Color.clear)
        }
    }

    private func copy(_ item: USDAFood) {
        guard let saved = data.save(item.food) else {
            Haptics.refused()
            return
        }
        path.append(.amount(saved))
    }

    /// Both entry points open the same portion or meal review. Only its confirmation logs food.
    private func row(_ item: RowItem, times: Int, open route: Route) -> some View {
        HStack(spacing: 4) {
            Button { openPortion(route) } label: { RowView(item: item).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the amount")
            Button { openPortion(route) } label: {
                VStack(spacing: 0) {
                    Image(systemName: "plus.circle.fill").font(Theme.font(24))
                        .symbolRenderingMode(.hierarchical).foregroundStyle(Theme.accent)
                    if times > 0 { Text("×\(times)").font(.caption2).foregroundStyle(Theme.text2) }
                }.frame(width: 48, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add \(item.label)")
            .accessibilityHint("Opens the portion before logging")
            .accessibilityValue(times == 0 ? "" : "Added \(times == 1 ? "once" : "\(times) times")")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 4))
        .listRowBackground(Theme.surface)
    }

    private func openPortion(_ route: Route) {
        searching = false
        path.append(route)
    }
}
