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
        /// Quick add, with kcal typed in the search field.
        case quick(Double?)
    }

    /// The list shown while nothing is searched for.
    enum Page: String, CaseIterable {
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
    @State var slot: MealSlot
    /// The day's kcal and protein left before anything is added.
    @State private var left: (kcal: Double?, protein: Double?)
    /// The day's entries from before the sheet opened.
    @State private var before: Set<UUID>
    /// Opened from a meal, rather than from the search button.
    private let fromMeal: Bool
    @State var page: Page
    @State var path: [Route] = []
    @State var query: String
    /// What was changed about the typed meal.
    @State private var answers: [String: MealSentence.Answer] = [:]
    /// The typed word a new or scanned food is for.
    @State var answering: MealSentence.Item?
    @State private var changing: MealSentence.Item?
    @FocusState private var searching: Bool
    @State var choices = FoodPicker.Choices.empty
    @State private var choicesSlot: MealSlot?
    @State var added = FoodPicker.Added.none
    @State private var scanning = false
    @State private var readingLabel = false
    @State private var started = false
    @State var pendingCode: String?
    @State var askConsent = false
    @State var looking = false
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

    var list: some View {
        List {
            if looking {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Looking up the barcode…").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }
            if let typedEnergy {
                Section {
                    Button { path.append(.quick(typedEnergy)) } label: {
                        Label("Quick add \(data.preferences.units.energyText(typedEnergy)) \(data.preferences.units.energyName)", systemImage: "bolt")
                    }
                } footer: {
                    Text("Logs the calories without a food; protein, carbs and fat can be added next.").foregroundStyle(Theme.text2)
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

    // MARK: A typed meal

    /// The search text read as a meal; nil while it is a plain search or only calories.
    private var reading: MealSentence.Reading? {
        typedEnergy == nil ? MealSentence.read(query, choices, answers: answers) : nil
    }

    /// kcal when the search is only an energy, offered as a quick add.
    private var typedEnergy: Double? {
        QuickAddForm.typedEnergy(query, units: data.preferences.units)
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
    func settle(_ item: MealSentence.Item, as food: Food) {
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

    var recent: [FoodPicker.Recent] {
        choices.recent.filter { FoodPicker.matches(query, $0.food.name, $0.food.brand) }
    }

    var foods: [Food] {
        choices.foods.filter { FoodPicker.matches(query, $0.name, $0.brand, $0.category) }
    }

    var meals: [FoodPicker.Meal] {
        choices.meals.filter { FoodPicker.matches(query, $0.meal.name) }
    }

    func energy(_ nutrients: Nutrients) -> String {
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
        case .quick(let energy):
            QuickAddView(data: data, day: day, slot: slot, energy: energy, left: leftNow) { back() }
        }
    }
}
