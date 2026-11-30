import SwiftUI

/// The add-food sheet: one list of recent foods, My foods and saved meals that the search
/// filters, with New food and Scan barcode below. Picking a food opens its amount; a scanned
/// barcode opens the saved food, or looks it up once Akshat has allowed it.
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
    /// The day's kcal and protein left before anything is added.
    let left: (kcal: Double?, protein: Double?)

    @Environment(\.dismiss) private var dismiss
    @State private var path: [Route] = []
    @State private var query = ""
    @State private var choices = FoodPicker.Choices.empty
    @State private var scanning = false
    @State private var startedScan = false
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
                            Text(choices.foods.isEmpty ? "No foods yet. Add one with New food or a barcode." : "No food matches.")
                                .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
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
                            Text(choices.meals.isEmpty ? "No saved meals yet. Long-press a logged meal on the Food page to save it."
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
                Section {
                    Button { path.append(.newFood(nil, .manual)) } label: { Label("New food", systemImage: "plus") }
                    Button { scanning = true } label: { Label("Scan barcode", systemImage: "barcode.viewfinder") }
                    if OpenFoodFacts.hasAnswered() {
                        Toggle("Look up barcodes on Open Food Facts", isOn: $lookupAllowed)
                            .onChange(of: lookupAllowed) { _, allowed in OpenFoodFacts.setAllowed(allowed) }
                    }
                } footer: {
                    if OpenFoodFacts.hasAnswered() {
                        Text("Only the barcode number is sent. \(OpenFoodFacts.attribution)").foregroundStyle(Theme.text2)
                    }
                }
                .listRowBackground(Theme.surface)
                if let error = data.error {
                    Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
                }
            }
            .flowPage()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods and meals")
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
            guard start == .scan, !startedScan else { return }
            startedScan = true
            scanning = true
        }
    }

    private var title: String {
        switch start {
        case .search, .scan: "Add food"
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
            FoodAmountView(data: data, mode: .log(food, last: choices.lastAmounts[food.id]), day: day, left: left) { dismiss() }
        case .newFood(let draft, let lookup):
            FoodEditorView(data: data, draft: draft, lookup: lookup) { saved in path = [.amount(saved)] }
        case .meal(let meal):
            SavedMealLogView(data: data, meal: meal, foods: choices.foods, day: day) { dismiss() }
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
