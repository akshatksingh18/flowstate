import SwiftUI

/// The add-food sheet. It stays open: + beside a food logs it into the meal in the title, at the
/// amount last time, and the bar at the bottom counts what this visit added; tapping the name opens
/// its amount first. Search runs over everything, with the barcode scanner in its field; a scanned
/// barcode opens the saved food, or looks it up once lookups are allowed in Settings. A whole meal
/// typed into the search field ("2 eggs, toast") is read as its foods and logged with one button.
struct FoodAddView: View {
    enum Start: String, Identifiable {
        case search, myFoods, meals, scan
        var id: Self { self }
    }

    enum Route: Hashable {
        case amount(Food)
        case newFood(Food?, FoodEditorView.Lookup)
        case meal(SavedMeal)
        case portion(Recipe)
        case recipe(Recipe?, again: Bool)
        case fill(MealSlot)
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
    @State private var query: String
    /// What was changed about the typed meal.
    @State private var answers: [String: MealSentence.Answer] = [:]
    /// The typed word a new or scanned food is for.
    @State private var answering: MealSentence.Item?
    @State private var changing: MealSentence.Item?
    @FocusState private var searching: Bool
    @State private var choices = FoodPicker.Choices.empty
    @State private var choicesSlot: MealSlot?
    @State private var added = FoodPicker.Added.none
    @State private var scanning = false
    @State private var readingLabel = false
    @State private var started = false
    @State private var pendingCode: String?
    @State private var askConsent = false
    @State private var looking = false
    @State private var lookupAllowed = OpenFoodFacts.isAllowed()

    /// `slot` is the meal it was opened from; without one, the meal for the time of day. `left` is the
    /// day's kcal and protein left as it opens, `text` a meal already typed.
    init(data: ScreenData, day: Day, start: Start, slot: MealSlot? = nil, left: (kcal: Double?, protein: Double?), text: String = "") {
        self.data = data
        self.day = day
        self.start = start
        fromMeal = slot != nil
        _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
        _left = State(initialValue: left)
        _before = State(initialValue: [])
        _query = State(initialValue: text)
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
                    if let reading {
                        if !reading.items.isEmpty { mealBar(reading) }
                    } else if added.count > 0 {
                        addedBar
                    }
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
                .onChange(of: path) { if path.isEmpty { answering = nil } }
                .sheet(item: $changing) { item in
                    MealItemView(item: item, choices: choices, units: data.preferences.units,
                                 setAmount: { answers[item.id] = MealSentence.Answer(amount: $0) },
                                 setFood: { settle(item, as: $0) })
                }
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
                .fullScreenCover(isPresented: $readingLabel) {
                    LabelScanView(
                        onRead: { reading in
                            readingLabel = false
                            path.append(.newFood(Food(name: "", unit: reading.unit, nutrientsPerBase: reading.nutrients,
                                                      servingAmount: reading.servingAmount,
                                                      servingLabel: reading.basis == .perServing ? "1 serving" : ""),
                                                 .label(reading.note)))
                        },
                        onType: {
                            readingLabel = false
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
            if let reading {
                sentenceSection(reading)
            } else {
                if shows(.recent) { recentSections }
                if shows(.myFoods) { foodSection }
                if shows(.myFoods), !query.isEmpty { usdaSection }
                if shows(.meals) { mealSection }
            }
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
                TextField("Search, or type a meal", text: $query, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($searching)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .padding(.vertical, 10)
                    .onChange(of: query) {
                        answering = nil
                        if query.isEmpty { answers = [:] }
                        // Return ends typing; a line break inside a pasted list stays.
                        guard query.hasSuffix("\n") else { return }
                        query.removeLast()
                        searching = false
                    }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.text2).frame(width: 32, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear the search")
                }
                Button {
                    answering = nil
                    scanning = true
                } label: {
                    Image(systemName: "barcode.viewfinder").font(Theme.font(20)).foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Scan barcode")
                Button {
                    answering = nil
                    readingLabel = true
                } label: {
                    Image(systemName: "text.viewfinder").font(Theme.font(20)).foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Scan a nutrition label")
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.surfaceHigh))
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
                newFoodRow
                newRecipeRow
            } footer: {
                if recent.isEmpty {
                    Text("Foods you log show up here, one tap away. Scan a barcode, or add a food once.").foregroundStyle(Theme.text2)
                } else {
                    Text("+ adds the amount shown to \(slot.title.lowercased()). Tap a name to change the amount first. Or type a whole meal, like “2 eggs, toast”.").foregroundStyle(Theme.text2)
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
        let recipe = choices.recipe(food)
        let portion = recipe.map { RecipeModel.oneLine($0) } ?? FoodModel.amount(amount, food.unit)
        let brand = food.source == .usda ? "USDA" : food.brand
        return row(RowItem(food.name, sub: brand.isEmpty ? portion : "\(brand) · \(portion)",
                           value: energy(food.nutrients(amount: amount)), unit: data.preferences.units.energyName),
                   times: added.times(food), open: recipe.map { Route.portion($0) } ?? .amount(food)) {
            data.log(food, amount: amount, slot: slot, on: day)
        }
    }

    /// USDA's foods matching the search, stored on the phone. Picking one copies it into My foods.
    @ViewBuilder
    private var usdaSection: some View {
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
        }
    }

    private func copy(_ item: USDAFood) {
        guard let saved = data.save(item.food) else {
            Haptics.refused()
            return
        }
        path.append(.amount(saved))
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
            Image(systemName: "plus.circle.fill").font(Theme.font(26)).symbolRenderingMode(.hierarchical).foregroundStyle(Theme.accent)
        case 1:
            Image(systemName: "checkmark.circle.fill").font(Theme.font(26)).foregroundStyle(Theme.accent)
        default:
            Text("×\(times)").font(Theme.number(15, weight: .bold)).foregroundStyle(Theme.page)
                .frame(minWidth: 28, minHeight: 28)
                .background(Capsule().fill(Theme.accent))
        }
    }

    // MARK: A typed meal

    /// The search text read as a meal; nil while it is a plain search.
    private var reading: MealSentence.Reading? {
        MealSentence.read(query, choices, answers: answers)
    }

    private func sentenceSection(_ reading: MealSentence.Reading) -> some View {
        Section {
            MealSentenceRows(
                reading: reading, units: data.preferences.units,
                open: { changing = $0 },
                pick: { settle($0, as: $1) },
                choose: { changing = $0 },
                newFood: { item in
                    path.append(.newFood(Food(name: MealSentenceModel.draftName(item), nutrientsPerBase: Nutrients()), .manual))
                    answering = item
                },
                scan: { item in
                    answering = item
                    scanning = true
                },
                leaveOut: { answers[$0.id] = MealSentence.Answer(leftOut: true) }
            )
        } footer: {
            Text("One word searches as before. A comma or an amount turns it into a meal.").foregroundStyle(Theme.text2)
        }
    }

    /// The word in the sentence means this food from now on.
    private func settle(_ item: MealSentence.Item, as food: Food) {
        answers[item.id] = nil
        if data.remember(item.key, as: food) { Haptics.tick() } else { Haptics.refused() }
    }

    private func mealBar(_ reading: MealSentence.Reading) -> some View {
        let units = data.preferences.units
        return VStack(spacing: 10) {
            if reading.total.energy != nil {
                SideBySide(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(energy(reading.total)).font(Theme.number(20, weight: .bold))
                        Text(units.energyName).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    }
                    SideGap()
                    if let after = MealSentenceModel.after(reading.total, left: leftNow.kcal, units: units) {
                        Text(after).font(Theme.font(13)).foregroundStyle(Theme.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            Button { logMeal(reading) } label: {
                Text(reading.isReady ? MealSentenceModel.logTitle(reading) : "Answer the question above")
                    .font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(reading.isReady ? Theme.page : Theme.text2)
            .disabled(!reading.isReady)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(PanelSurface())
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
    }

    private func logMeal(_ reading: MealSentence.Reading) {
        guard data.log(reading, slot: slot, on: day) != nil else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        query = ""
        searching = false
    }

    // MARK: What was added

    private var addedBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(FoodModel.addedLine(added, units: data.preferences.units)).font(Theme.font(15, weight: .semibold))
                if let line = FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: added.nutrients, isToday: day == Day(.now),
                                                 units: data.preferences.units) {
                    Text(line).font(Theme.font(13)).foregroundStyle(Theme.text2)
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
            if start == .search, !fromMeal, query.isEmpty {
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
        if DemoMode.page == "recipe", path.isEmpty, let dish = fresh.recipes.first { path = [.recipe(dish, again: false)] }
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
            FoodEditorView(data: data, draft: draft, lookup: lookup) { saved in
                guard let item = answering else {
                    path = [.amount(saved)]
                    return
                }
                settle(item, as: saved)
                path = []
            }
        case .meal(let meal):
            SavedMealLogView(data: data, meal: meal, foods: choices.foods, day: day, slot: slot) { back() }
        case .portion(let recipe):
            RecipePortionView(data: data, recipe: recipe, day: day, slot: slot, left: leftNow,
                              onEdit: { path.append(.recipe(recipe, again: false)) },
                              onCookAgain: { path.append(.recipe(recipe, again: true)) },
                              onDone: { back() })
                .id(recipe)
        case .recipe(let recipe, let again):
            RecipeEditorView(data: data, recipe: recipe, again: again) { saved in path = [.portion(saved)] }
        case .fill(let slot):
            MealFillView(data: data, slot: slot, day: day) { _ in back() }
        }
    }

    // MARK: Barcode

    private func draft(_ code: String) -> Food {
        Food(name: "", barcode: code, nutrientsPerBase: Nutrients())
    }

    private func handle(_ code: String) {
        if let food = data.food(barcode: code) {
            if let item = answering {
                settle(item, as: food)
                answering = nil
            } else {
                path.append(.amount(food))
            }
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
