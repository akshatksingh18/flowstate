import SwiftUI

/// The add-food sheet: Scan barcode and New food, then one list of recent foods, My foods and
/// saved meals that the search filters. Opened from a meal, everything goes into that meal.
/// Picking a food opens its amount; a scanned barcode opens the saved food, or looks it up once
/// lookups are allowed in Settings.
struct FoodAddView: View {
    enum Start: String, Identifiable {
        case search, myFoods, meals, scan
        var id: Self { self }
    }

    enum Route: Hashable {
        case amount(Food)
        case newFood(Food?, FoodEditorView.Lookup)
        case meal(SavedMeal)
    }

    let data: ScreenData
    let day: Day
    let start: Start
    /// The meal it was opened from.
    var slot: MealSlot?
    /// The day's kcal and protein left before anything is added.
    let left: (kcal: Double?, protein: Double?)

    @Environment(\.dismiss) private var dismiss
    @State private var path: [Route] = []
    @State private var query = ""
    @State private var searching = false
    @State private var choices = FoodPicker.Choices.empty
    @State private var scanning = false
    @State private var started = false
    @State private var pendingCode: String?
    @State private var askConsent = false
    @State private var looking = false
    @State private var lookupAllowed = OpenFoodFacts.isAllowed()

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if looking {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Looking up the barcode…").foregroundStyle(Theme.text2)
                    }
                    .listRowBackground(Theme.surface)
                }
                if start != .meals, query.isEmpty { addSection }
                if start == .search || start == .scan, !recent.isEmpty {
                    Section("Recent") {
                        ForEach(recent, id: \.food.id) { item in
                            row(RowItem(item.food.name, sub: "\(FoodModel.amount(item.amount, item.food.unit)) last time",
                                        value: energy(item.food.nutrients(amount: item.amount)), unit: data.preferences.units.energyName)) {
                                path.append(.amount(item.food))
                            }
                        }
                    }
                }
                if start != .meals {
                    Section("My foods") {
                        if foods.isEmpty {
                            Text(choices.foods.isEmpty ? "Nothing here yet. Scan a barcode or add a food once, and it's here to pick next time."
                                : "Nothing called “\(query)” yet.")
                                .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
                        }
                        if !query.isEmpty {
                            Button { path.append(.newFood(Food(name: query, nutrientsPerBase: Nutrients()), .manual)) } label: {
                                Label("Add “\(query)” as a new food", systemImage: "plus")
                            }
                            .listRowBackground(Theme.surface)
                        }
                        ForEach(foods, id: \.id) { food in
                            row(RowItem(food.name, sub: foodSub(food), value: energy(food.nutrientsPerBase), unit: data.preferences.units.energyName)) {
                                path.append(.amount(food))
                            }
                            .swipeActions {
                                Button("Delete", role: .destructive) { data.deleteFood(food.id) }
                            }
                        }
                    }
                }
                if start != .myFoods {
                    Section("Saved meals") {
                        if meals.isEmpty {
                            Text(choices.meals.isEmpty ? "None yet. Log a meal, then tap ••• beside it on the Food page to save it for next time."
                                : "No saved meal matches.")
                                .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
                        }
                        ForEach(meals, id: \.meal.id) { item in
                            row(RowItem(item.meal.name, sub: item.meal.items.count == 1 ? "1 item" : "\(item.meal.items.count) items",
                                        value: energy(item.nutrients), unit: data.preferences.units.energyName)) {
                                path.append(.meal(item.meal))
                            }
                        }
                    }
                }
                if OpenFoodFacts.hasAnswered() {
                    Section {
                        Toggle("Look up barcodes on Open Food Facts", isOn: $lookupAllowed)
                            .onChange(of: lookupAllowed) { _, allowed in OpenFoodFacts.setAllowed(allowed) }
                    } footer: {
                        Text("Only the barcode number is sent. \(OpenFoodFacts.attribution)").foregroundStyle(Theme.text2)
                    }
                    .listRowBackground(Theme.surface)
                }
                if let error = data.error {
                    Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .flowPage()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods and meals")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationDestination(for: Route.self) { destination($0) }
            .task(id: data.revision) { choices = data.foodChoices(on: day) }
            .fullScreenCover(isPresented: $scanning) {
                BarcodeScanView(
                    onCode: { code in
                        scanning = false
                        handle(code)
                    },
                    onType: {
                        scanning = false
                        path.append(.newFood(nil, .manual))
                    }
                )
            }
            .alert("Look up barcodes online?", isPresented: $askConsent, presenting: pendingCode) { code in
                Button("Not now", role: .cancel) { path.append(.newFood(draft(code), .manual)) }
                Button("Allow") {
                    OpenFoodFacts.setAllowed(true)
                    lookupAllowed = true
                    lookup(code)
                }
            } message: { _ in
                Text("FlowState sends only the barcode number to Open Food Facts, nothing else. Barcodes you saved before are found without it. You can turn it off at the foot of this list.")
            }
        }
        .onAppear {
            guard !started else { return }
            started = true
            // Search opens ready to type; a meal's + opens on the list, where a recent food is one tap.
            if start == .search, slot == nil { searching = true }
            if start == .scan { scanning = true }
        }
    }

    private var addSection: some View {
        Section {
            HStack(spacing: 8) {
                addButton("Scan barcode", "barcode.viewfinder") { scanning = true }
                addButton("New food", "plus") { path.append(.newFood(nil, .manual)) }
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func addButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(PanelSurface())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
    }

    private var title: String {
        switch start {
        case .search, .scan: FoodModel.addTitle(slot)
        case .myFoods: "My foods"
        case .meals: "Saved meals"
        }
    }

    private var recent: [FoodPicker.Recent] {
        choices.recent.filter { FoodPicker.matches(query, $0.food.name, $0.food.brand) }
    }

    private var foods: [Food] {
        choices.foods.filter { FoodPicker.matches(query, $0.name, $0.brand, $0.category) }
    }

    private var meals: [FoodPicker.Meal] {
        choices.meals.filter { FoodPicker.matches(query, $0.meal.name) }
    }

    private func row(_ item: RowItem, action: @escaping () -> Void) -> some View {
        Button(action: action) { RowView(item: item).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .listRowInsets(RowView.listInsets)
            .listRowBackground(Theme.surface)
    }

    private func energy(_ nutrients: Nutrients) -> String {
        nutrients.energy.map { data.preferences.units.energyText($0) } ?? "—"
    }

    private func foodSub(_ food: Food) -> String {
        let base = "per \(FoodModel.amount(food.unit.baseAmount, food.unit))"
        return food.brand.isEmpty ? base : "\(food.brand) · \(base)"
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .amount(let food):
            FoodAmountView(data: data, mode: .log(food, last: choices.lastAmounts[food.id]), day: day, slot: slot,
                           left: left) { dismiss() }
        case .newFood(let draft, let lookup):
            FoodEditorView(data: data, draft: draft, lookup: lookup) { saved in path = [.amount(saved)] }
        case .meal(let meal):
            SavedMealLogView(data: data, meal: meal, foods: choices.foods, day: day, slot: slot) { dismiss() }
        }
    }

    // MARK: Barcode

    private func draft(_ code: String) -> Food {
        Food(name: "", barcode: code, nutrientsPerBase: Nutrients())
    }

    private func handle(_ code: String) {
        if let food = data.food(barcode: code) {
            path.append(.amount(food))
        } else if OpenFoodFacts.isAllowed() {
            lookup(code)
        } else if OpenFoodFacts.hasAnswered() {
            path.append(.newFood(draft(code), .manual))
        } else {
            pendingCode = code
            askConsent = true
        }
    }

    private func lookup(_ code: String) {
        looking = true
        Task {
            let route: Route
            do {
                let product = try await OpenFoodFacts.lookup(code)
                route = .newFood(product.draftFood(), .found(needsCheck: product.needsCheck))
            } catch OpenFoodFacts.Failure.notFound {
                route = .newFood(draft(code), .notFound)
            } catch {
                route = .newFood(draft(code), .failed(Self.message(error)))
            }
            looking = false
            path.append(route)
        }
    }

    private static func message(_ error: Error) -> String {
        switch error as? OpenFoodFacts.Failure {
        case .badResponse(let status): "Open Food Facts answered with status \(status)."
        case .unreadable: "Open Food Facts sent an answer that couldn't be read."
        case .invalidBarcode: "The barcode's check digit is wrong."
        case .notAllowed: "Barcode lookup is turned off."
        case .notFound: "Open Food Facts has no record of this barcode."
        case nil: error.localizedDescription
        }
    }
}
