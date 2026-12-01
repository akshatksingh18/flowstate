import SwiftUI

/// The add-food sheet. It stays open: + beside a food logs it into the meal in the title, at the
/// amount last time, and the bar at the bottom counts what this visit added; tapping the name opens
/// its amount first. Search runs over everything, with the barcode scanner in its field; a scanned
/// barcode opens the saved food, or looks it up once lookups are allowed in Settings.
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

    /// The list shown while nothing is searched for.
    private enum Page: String, CaseIterable {
        case recent = "Recent", myFoods = "My foods", meals = "Saved meals"
    }

    private struct Reload: Equatable {
        let revision: Int
        let slot: MealSlot
    }

    let data: ScreenData
    let day: Day
    let start: Start

    @Environment(\.dismiss) private var dismiss
    @State private var slot: MealSlot
    /// The day's kcal and protein left before anything is added.
    @State private var left: (kcal: Double?, protein: Double?)
    /// The day's entries from before the sheet opened.
    @State private var before: Set<UUID>
    /// Opened from a meal, rather than from the search button.
    private let fromMeal: Bool
    @State private var page: Page
    @State private var path: [Route] = []
    @State private var query = ""
    @FocusState private var searching: Bool
    @State private var choices = FoodPicker.Choices.empty
    @State private var choicesSlot: MealSlot?
    @State private var added = FoodPicker.Added.none
    @State private var scanning = false
    @State private var started = false
    @State private var pendingCode: String?
    @State private var askConsent = false
    @State private var looking = false
    @State private var lookupAllowed = OpenFoodFacts.isAllowed()

    /// `slot` is the meal it was opened from; without one, the meal for the time of day. `left` is the
    /// day's kcal and protein left as it opens.
    init(data: ScreenData, day: Day, start: Start, slot: MealSlot? = nil, left: (kcal: Double?, protein: Double?)) {
        self.data = data
        self.day = day
        self.start = start
        fromMeal = slot != nil
        _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
        _left = State(initialValue: left)
        _before = State(initialValue: [])
        let page: Page = switch start {
        case .search, .scan: .recent
        case .myFoods: .myFoods
        case .meals: .meals
        }
        _page = State(initialValue: page)
    }

    var body: some View {
        NavigationStack(path: $path) {
            list
                .scrollDismissesKeyboard(.immediately)
                .safeAreaBar(edge: .top, spacing: 0) { searchBar }
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    if added.count > 0 { addedBar }
                }
                .flowPage()
                .navigationTitle(FoodModel.addTitle(slot))
                .navigationBarTitleDisplayMode(.inline)
                .toolbarTitleMenu {
                    Picker("Meal", selection: $slot) {
                        ForEach(MealSlot.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
                .navigationDestination(for: Route.self) { destination($0) }
                .task(id: Reload(revision: data.revision, slot: slot)) { load() }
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
    }

    private var list: some View {
        List {
            if looking {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Looking up the barcode…").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }
            if shows(.recent) { recentSections }
            if shows(.myFoods) { foodSection }
            if shows(.meals) { mealSection }
            if OpenFoodFacts.hasAnswered(), query.isEmpty {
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
    }

    /// A search looks through every page; otherwise the chosen one shows.
    private func shows(_ page: Page) -> Bool {
        !query.isEmpty || self.page == page
    }

    // MARK: Search

    private var searchBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.text2).accessibilityHidden(true)
                TextField("Search foods and meals", text: $query)
                    .focused($searching)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.text2).frame(width: 32, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear the search")
                }
                Button { scanning = true } label: {
                    Image(systemName: "barcode.viewfinder").font(.system(size: 20)).foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Scan barcode")
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .background(Capsule().fill(Theme.surfaceHigh))
            if query.isEmpty {
                Picker("List", selection: $page) {
                    ForEach(Page.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 8)
    }

    // MARK: Lists

    @ViewBuilder
    private var recentSections: some View {
        let usual = recent.filter(\.usual)
        let others = recent.filter { !$0.usual }
        if !usual.isEmpty {
            Section(FoodModel.usualTitle(slot)) { recentRows(usual) }
        }
        if !others.isEmpty {
            Section("Recent") { recentRows(others) }
        }
        if query.isEmpty {
            Section {
                newFoodRow
            } footer: {
                if recent.isEmpty {
                    Text("Foods you log show up here, one tap away. Scan a barcode, or add a food once.").foregroundStyle(Theme.text2)
                } else {
                    Text("+ adds the amount shown to \(slot.title.lowercased()). Tap a name to change the amount first.").foregroundStyle(Theme.text2)
                }
            }
        }
    }

    private func recentRows(_ items: [FoodPicker.Recent]) -> some View {
        ForEach(items, id: \.food.id) { item in foodRow(item.food, amount: item.amount) }
    }

    private var foodSection: some View {
        Section("My foods") {
            if foods.isEmpty {
                Text(choices.foods.isEmpty ? "Nothing here yet. Scan a barcode or add a food once, and it's here to pick next time."
                    : "Nothing called “\(query)” yet.")
                    .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
            }
            newFoodRow
            // A search already lists its recent matches above.
            ForEach(foods.filter { food in query.isEmpty || !recent.contains { $0.food.id == food.id } }, id: \.id) { food in
                foodRow(food, amount: FoodPicker.defaultAmount(food, last: choices.lastAmounts[food.id]))
                    .swipeActions {
                        Button("Delete", role: .destructive) { data.deleteFood(food.id) }
                    }
            }
        }
    }

    private var newFoodRow: some View {
        Button {
            path.append(.newFood(query.isEmpty ? nil : Food(name: query, nutrientsPerBase: Nutrients()), .manual))
        } label: {
            Label(query.isEmpty ? "New food" : "Add “\(query)” as a new food", systemImage: "plus")
        }
        .listRowBackground(Theme.surface)
    }

    private var mealSection: some View {
        Section("Saved meals") {
            if meals.isEmpty {
                Text(choices.meals.isEmpty ? "None yet. Log a meal, then tap ••• beside it on the Food page to save it for next time."
                    : "No saved meal matches.")
                    .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
            }
            ForEach(meals, id: \.meal.id) { item in
                row(RowItem(item.meal.name, sub: item.meal.items.count == 1 ? "1 item" : "\(item.meal.items.count) items",
                            value: energy(item.nutrients), unit: data.preferences.units.energyName),
                    times: added.times(item.meal), open: .meal(item.meal)) {
                    data.log(item.meal, slot: slot, on: day)
                }
            }
        }
    }

    private func foodRow(_ food: Food, amount: Double) -> some View {
        let portion = FoodModel.amount(amount, food.unit)
        return row(RowItem(food.name, sub: food.brand.isEmpty ? portion : "\(food.brand) · \(portion)",
                           value: energy(food.nutrients(amount: amount)), unit: data.preferences.units.energyName),
                   times: added.times(food), open: .amount(food)) {
            data.log(food, amount: amount, slot: slot, on: day)
        }
    }

    /// A row whose name opens the amount and whose + logs it as shown, counting the times it did.
    private func row(_ item: RowItem, times: Int, open route: Route, log: @escaping () -> Bool) -> some View {
        HStack(spacing: 4) {
            Button { path.append(route) } label: { RowView(item: item).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the amount")
            Button {
                if log() { Haptics.saved() } else { Haptics.refused() }
            } label: {
                addMark(times).frame(width: 48, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add \(item.label)")
            .accessibilityValue(times == 0 ? "" : "Added \(times == 1 ? "once" : "\(times) times")")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 4))
        .listRowBackground(Theme.surface)
    }

    @ViewBuilder
    private func addMark(_ times: Int) -> some View {
        switch times {
        case 0:
            Image(systemName: "plus.circle.fill").font(.system(size: 26)).symbolRenderingMode(.hierarchical).foregroundStyle(Theme.accent)
        case 1:
            Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(Theme.accent)
        default:
            Text("×\(times)").font(Theme.number(15, weight: .bold)).foregroundStyle(Theme.page)
                .frame(minWidth: 28, minHeight: 28)
                .background(Capsule().fill(Theme.accent))
        }
    }

    // MARK: What was added

    private var addedBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(FoodModel.addedLine(added, units: data.preferences.units)).font(.system(size: 15, weight: .semibold))
                if let line = FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: added.nutrients, isToday: day == Day(.now),
                                                 units: data.preferences.units) {
                    Text(line).font(.system(size: 13)).foregroundStyle(Theme.text2)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button("Undo") {
                if data.delete(added.latest) { Haptics.tick() } else { Haptics.refused() }
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .accessibilityHint("Removes what was added last")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(PanelSurface())
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
    }

    private var leftNow: (kcal: Double?, protein: Double?) {
        (left.kcal.map { $0 - (added.nutrients.energy ?? 0) }, left.protein.map { $0 - (added.nutrients.protein ?? 0) })
    }

    private func load() {
        if !started {
            started = true
            before = Set(data.entries(on: day).map(\.id))
            // Search opens ready to type; a meal's + opens on the list, where a usual food is one tap.
            if start == .search, !fromMeal {
                Task {
                    // The field takes focus once the sheet has settled.
                    try? await Task.sleep(for: .milliseconds(400))
                    searching = true
                }
            }
            if start == .scan { scanning = true }
        }
        var fresh = data.foodChoices(on: day, slot: slot)
        if choicesSlot == slot { fresh.recent = FoodPicker.keepingOrder(fresh.recent, of: choices.recent) }
        choices = fresh
        choicesSlot = slot
        added = FoodPicker.added(data.entries(on: day), before: before)
        if DemoMode.page == "add-two", added.count == 0 {
            for item in fresh.recent.prefix(2) { data.log(item.food, amount: item.amount, slot: slot, on: day) }
        }
    }

    private func back() {
        path = []
        query = ""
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

    private func energy(_ nutrients: Nutrients) -> String {
        nutrients.energy.map { data.preferences.units.energyText($0) } ?? "—"
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .amount(let food):
            FoodAmountView(data: data, mode: .log(food, last: choices.lastAmounts[food.id]), day: day, slot: slot,
                           left: leftNow) { back() }
        case .newFood(let draft, let lookup):
            FoodEditorView(data: data, draft: draft, lookup: lookup) { saved in path = [.amount(saved)] }
        case .meal(let meal):
            SavedMealLogView(data: data, meal: meal, foods: choices.foods, day: day, slot: slot) { back() }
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
        case .invalidBarcode: "The barcode wasn't read cleanly."
        case .notAllowed: "Barcode lookup is turned off."
        case .notFound: "Open Food Facts has no record of this barcode."
        case nil: error.localizedDescription
        }
    }
}
