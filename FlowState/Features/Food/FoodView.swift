import Charts
import SwiftUI

/// The Food tab: one day's diary against the goal, the ways to add food and the calories burned,
/// then under This week the calorie bank and the goal check-in. Each meal's + adds food to it, its ••• copies an earlier day's, saves,
/// edits or deletes it, and tapping a logged line edits that line. Cooked dishes with portions left show
/// above the meals. An empty day offers an earlier one to copy, and what one tap logged can be undone.
struct FoodView: View {
    private struct EntrySheet: Identifiable {
        let id = UUID()
        let title: String
        let entries: [FoodEntry]
    }

    private struct Adding: Identifiable {
        let id = UUID()
        let start: FoodAddView.Start
        var slot: MealSlot?
        /// A meal already typed.
        var text = ""

        /// The one the demo page asks for.
        static var demo: Adding? {
            switch DemoMode.page {
            case "add-breakfast", "add-two": Adding(start: .search, slot: .breakfast)
            case "add-sentence": Adding(start: .search, slot: .dinner, text: "180 g salmon, rice, 2 bananas, yogurt")
            case "add-usda": Adding(start: .search, slot: .dinner, text: "chicken breast")
            case "recipe": Adding(start: .myFoods, slot: .dinner)
            case "add-question": Adding(start: .search, slot: .dinner, text: "salmon, rice, 200 ml kefir")
            default: nil
            }
        }
    }

    private struct Cooking: Identifiable {
        let id = UUID()
        let recipe: Recipe
    }

    private struct Copying: Identifiable {
        let id = UUID()
        let slot: MealSlot
    }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.tabStarts) private var starts
    /// Nil is today.
    @State private var chosenDay: Day?
    /// The day under a finger on the week's calorie chart, by its label.
    @State private var chosenBar: String?
    @State private var model: FoodModel?
    @State private var diary: FoodDiary?
    @State private var adding: Adding? = .demo
    /// The cooked dishes with portions left; only today's page shows them.
    @State private var pots: [Pot] = []
    @State private var cooking: Cooking?
    @State private var editingGoal = false
    @State private var editing: EntrySheet?
    @State private var savingMeal: FoodModel.Meal?
    @State private var mealName = ""
    @State private var deletingMeal: FoodModel.Meal?
    @State private var past: [MealSlot: [FoodPicker.PastMeal]] = [:]
    @State private var copying: Copying?
    /// Earlier days to copy whole, offered while this one is empty.
    @State private var pastDays: [FoodPicker.PastDay] = []
    @State private var copyingDay = DemoMode.page == "copy-day"
    @State private var toast: UndoToast?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        DayControl(day: $chosenDay.orToday, history: sync.history, weekday: data.preferences.weekday)
                        if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                        if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 24)
                }
                .task { await DemoMode.scrollToMarker(proxy) }
            }
            .tabPage()
            .undoToast($toast)
            .onChange(of: starts) { chosenDay = nil }
            .onChange(of: LaunchRequest.shared.onScreen, initial: true) {
                let asked: Adding
                switch LaunchRequest.shared.onScreen {
                case .scan: asked = Adding(start: .scan)
                case .meal(let text): asked = Adding(start: .search, text: text)
                default: return
                }
                LaunchRequest.shared.onScreen = nil
                chosenDay = nil
                adding = asked
            }
            .navigationTitle("Food")
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Goal") { editingGoal = true } }
            }
            .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) {
                let loaded = data.diary(on: day, profile: sync.profile, history: sync.history)
                diary = loaded
                model = FoodModel.make(loaded, today: Day(.now), units: units)
                past = data.pastMeals(before: day)
                pastDays = loaded.entries.isEmpty ? data.pastDays(before: day) : []
                pots = day == Day(.now) ? data.pots(now: .now) : []
                openDemoPot()
            }
            .sheet(item: $adding) { adding in
                FoodAddView(data: data, day: day, start: adding.start, slot: adding.slot, left: left, text: adding.text)
            }
            .sheet(item: $cooking) { cooking in
                RecipeSheet(data: data, recipe: cooking.recipe, day: day, left: left)
            }
            .sheet(item: $copying) { copying in
                CopyMealView(data: data, slot: copying.slot, day: day, past: past[copying.slot] ?? [])
            }
            .sheet(isPresented: $copyingDay) {
                CopyDayView(data: data, past: pastDays, copy: copy)
            }
            .sheet(isPresented: $editingGoal) {
                NavigationStack {
                    GoalEditorView(data: data, current: diary?.goal, maintenance: diary?.energy?.value?.total,
                                   learned: diary?.learned?.daily) { editingGoal = false }
                }
            }
            .sheet(item: $editing) { sheet in
                NavigationStack {
                    if sheet.entries.count == 1 {
                        FoodAmountView(data: data, mode: .edit(sheet.entries[0]), day: day, left: left) { editing = nil }
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = nil } }
                            }
                    } else {
                        FoodEntriesView(data: data, title: sheet.title, entries: sheet.entries, day: day, left: left) { editing = nil }
                    }
                }
            }
            .alert("Save \(savingMeal?.title ?? "") as a meal", isPresented: Binding(
                get: { savingMeal != nil }, set: { if !$0 { savingMeal = nil } }
            )) {
                TextField("Name", text: $mealName)
                Button("Save") {
                    if let meal = savingMeal {
                        data.saveMeal(name: mealName, slot: meal.slot, entries: meal.entries)
                    }
                    savingMeal = nil
                }
                .disabled(mealName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Cancel", role: .cancel) { savingMeal = nil }
            } message: {
                Text("It joins Saved meals with these foods at these amounts.")
            }
            .confirmationDialog(
                "Delete everything in \(deletingMeal?.title ?? "this meal")?",
                isPresented: Binding(get: { deletingMeal != nil }, set: { if !$0 { deletingMeal = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let meal = deletingMeal { data.delete(meal.entries) }
                    deletingMeal = nil
                }
            } message: {
                Text("The items are removed from the diary and from Apple Health.")
            }
        }
    }

    private var day: Day { chosenDay ?? Day(.now) }

    private var units: Units { data.preferences.units }

    /// The day's kcal and protein left against its goal.
    private var left: (kcal: Double?, protein: Double?) {
        data.left(on: day)
    }

    @ViewBuilder
    private func content(_ model: FoodModel) -> some View {
        Panel(footer: model.summary) { top(model) }

        addButtons

        if !pots.isEmpty {
            FridgePanel(pots: pots, units: units, open: { cooking = Cooking(recipe: $0.recipe) }, log: logPot, take: takePot, finish: finishPot)
        }

        if !pastDays.isEmpty { copyDay }

        ForEach(model.meals.indices, id: \.self) { index in
            mealPanel(model.meals[index])
        }

        if let dinner = model.dinner {
            Panel("Protein left for dinner") {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Format.number(dinner.protein)).font(Theme.number(26, weight: .bold))
                    Text("g protein · \(units.energyText(dinner.kcal)) \(units.energyName) left").font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                .padding(.bottom, 8)
                ForEach(dinner.options.indices, id: \.self) { index in
                    let option = dinner.options[index]
                    Rectangle().fill(Theme.line).frame(height: 1)
                    let item = RowItem(option.label, sub: option.sub, value: option.value, unit: units.energyName)
                    if let meal = option.meal {
                        AddRow(item: item, name: "Log \(option.label) to dinner") { logDinner(meal) }
                    } else {
                        RowView(item: item)
                    }
                }
            }
        }

        if let protein = model.proteinMeals { ProteinMealsPanel(meals: protein, isToday: day == Day(.now)).id("protein") }

        CaloriesBurnedPanel(model: model, units: units).id("burned")

        // The week's parts after the day's: the bank and the goal check-in.
        if model.bank != nil || diary?.checkIn != nil {
            Text("This week").font(Theme.font(22, weight: .bold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
        }
        if let bank = model.bank { self.bank(bank) }

        if let checkIn = diary?.checkIn, let mass = diary?.mass {
            CheckInPanel(words: CheckInWords.make(checkIn, mass: mass, units: units), how: CheckInWords.how(checkIn, mass: mass, units: units),
                         use: { useCheckIn(checkIn) }, dismiss: { data.dismiss(checkIn) })
        }

        HowLink(how: .food(spread: diary?.spread ?? .even))
    }

    private var addButtons: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 8) {
            addButton("Scan", "barcode.viewfinder", .scan)
            addButton("Search", "magnifyingglass", .search)
            addButton("My foods", "fork.knife", .myFoods)
            addButton("Saved meals", "bookmark", .meals)
        }
    }

    private func addButton(_ title: String, _ symbol: String, _ start: FoodAddView.Start) -> some View {
        Button { adding = Adding(start: start) } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(Theme.font(18)).frame(minHeight: 22)
                Text(title).font(Theme.font(12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(PanelSurface())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }

    /// One meal: + adds food to it, ••• copies an earlier day's, saves, edits or deletes it, each line
    /// opens its entries.
    private func mealPanel(_ meal: FoodModel.Meal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SideBySide(spacing: 0) {
                    Text(meal.title).font(Theme.font(17, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    SideGap()
                    if meal.kcal > 0 {
                        Text("\(units.energyText(meal.kcal)) \(units.energyName)").font(.caption).foregroundStyle(Theme.text2)
                            .padding(.trailing, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !meal.lines.isEmpty || past[meal.slot]?.isEmpty == false { mealMenu(meal) }
                Button { add(to: meal) } label: {
                    Image(systemName: "plus.circle.fill").font(Theme.font(24)).symbolRenderingMode(.hierarchical)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                .accessibilityLabel(FoodModel.addTitle(meal.slot))
            }
            .padding(.leading, 4)
            Panel(flush: true) {
                if meal.lines.isEmpty {
                    Button { add(to: meal) } label: {
                        Text(FoodModel.addLabel(meal.slot)).font(Theme.font(15)).foregroundStyle(Theme.text2)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                ForEach(meal.lines.indices, id: \.self) { index in
                    let line = meal.lines[index]
                    Button { editing = EntrySheet(title: line.label, entries: meal.lineEntries[index]) } label: {
                        RowView(item: RowItem(line.label, sub: line.sub, value: line.kcal.map { units.energyText($0) } ?? "—",
                                              unit: units.energyName))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Changes or deletes it")
                    if index < meal.lines.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
                }
            }
        }
    }

    private func add(to meal: FoodModel.Meal) {
        adding = Adding(start: .search, slot: meal.slot)
    }

    private func copy(_ past: FoodPicker.PastMeal, to slot: MealSlot) {
        if data.copy(past.entries, to: slot, on: day) { Haptics.saved() } else { Haptics.refused() }
    }

    /// Offered while the day is empty: the day before with one tap, or any recent day.
    private var copyDay: some View {
        let last = pastDays.first { $0.day == day.adding(days: -1) }
        return VStack(alignment: .leading, spacing: 0) {
            if let last {
                let name = FoodModel.dayName(last.day, today: Day(.now))
                Panel(flush: true) {
                    AddRow(item: RowItem("Same as \(name)", sub: FoodModel.mealNames(last.entries),
                                         value: last.nutrients.energy.map { units.energyText($0) }, unit: units.energyName),
                           name: "Copy all of \(name)") { _ = copy(last) }
                }
            }
            if last == nil || pastDays.count > 1 {
                Button { copyingDay = true } label: {
                    Text(last == nil ? "Copy an earlier day" : "Choose another day")
                        .font(Theme.font(15, weight: .semibold)).foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
            }
        }
    }

    private func copy(_ past: FoodPicker.PastDay) -> Bool {
        offerUndo(data.copy(past, to: day), "Copied \(FoodModel.dayName(past.day, today: Day(.now)))")
    }

    private func useCheckIn(_ checkIn: GoalCheckIn) {
        guard let undo = data.use(checkIn, on: day), let suggested = checkIn.suggested else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: "Food goal set to \(units.energyText(suggested)) \(units.energyName)", undo: undo)
    }

    private func logDinner(_ meal: SavedMeal) {
        _ = offerUndo(data.logSaved(meal, slot: .dinner, on: day), "\(meal.name) logged to dinner")
    }

    private func logPot(_ pot: Pot) {
        let slot = FoodPicker.slot(at: .now)
        _ = offerUndo(data.log(pot, slot: slot, on: day), "\(pot.recipe.name) logged to \(slot.title.lowercased())")
    }

    private func takePot(_ pot: Pot) {
        offerPotUndo(pot, done: data.take(pot), "One portion of \(pot.recipe.name) taken off")
    }

    private func finishPot(_ pot: Pot) {
        offerPotUndo(pot, done: data.finish(pot), "\(pot.recipe.name) finished")
    }

    private func offerPotUndo(_ pot: Pot, done: Bool, _ what: String) {
        guard done else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: what) { [data] in data.restore(pot) }
    }

    /// The demo's "portion" page: the first dish's sheet.
    private func openDemoPot() {
        guard DemoMode.page == "portion", cooking == nil, let pot = pots.first else { return }
        cooking = Cooking(recipe: pot.recipe)
    }

    private func offerUndo(_ made: [FoodEntry]?, _ what: String) -> Bool {
        guard let made else {
            Haptics.refused()
            return false
        }
        Haptics.saved()
        let text = FoodModel.toast(what, NutrientTotals(made.map(\.nutrients)).total, units: units)
        toast = UndoToast(text: text) { [data] in data.delete(made) }
        return true
    }

    private func mealMenu(_ meal: FoodModel.Meal) -> some View {
        Menu {
            if let last = past[meal.slot]?.first {
                if last.day == day.adding(days: -1) {
                    Button { copy(last, to: meal.slot) } label: {
                        Label(FoodModel.copyTitle(meal.slot, from: last.day, today: Day(.now)), systemImage: "doc.on.doc")
                    }
                }
                Button { copying = Copying(slot: meal.slot) } label: {
                    Label("Copy from another day", systemImage: "calendar")
                }
            }
            if !meal.lines.isEmpty {
                Button {
                    mealName = meal.title
                    savingMeal = meal
                } label: { Label("Save as a meal", systemImage: "bookmark") }
                Button { editing = EntrySheet(title: meal.title, entries: meal.entries) } label: {
                    Label("Edit amounts", systemImage: "slider.horizontal.3")
                }
                Button(role: .destructive) { deletingMeal = meal } label: {
                    Label("Delete \(meal.title.lowercased())", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis").font(Theme.font(16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Theme.text2)
        .accessibilityLabel("\(meal.title) options")
    }

    private func top(_ model: FoodModel) -> some View {
        let left = model.goal.map { $0 - model.eaten }
        return SideBySide(spacing: 16, from: .xxLarge) {
            ScoreRing(fraction: model.goal.map { $0 > 0 ? model.eaten / $0 : 0 } ?? 0, color: Theme.food, size: 104,
                      text: units.energyText(left.map { abs($0) } ?? model.eaten),
                      sub: left.map { $0 >= 0 ? "left of goal" : "over goal" } ?? "\(units.energyName) eaten")
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                ForEach(model.macros.indices, id: \.self) { index in
                    let macro = model.macros[index]
                    GridRow {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(macro.name).font(Theme.font(13))
                            Text("\(Format.number(macro.eaten))\(macro.goal.map { " / \(Format.number($0))" } ?? "") g")
                                .font(Theme.number(11.5, weight: .regular)).foregroundStyle(Theme.text2)
                        }
                        MeterBar(fraction: macro.goal.map { $0 > 0 ? macro.eaten / $0 : 0 } ?? 0, color: Theme.food, width: 96, height: 6)
                    }
                }
            }
        }
    }

    private func bank(_ bank: FoodModel.Bank) -> some View {
        Panel("This week's calories", trailing: bank.range) {
            SideBySide(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(units.energyText(bank.weekLeft)).font(Theme.number(26, weight: .bold))
                    Text("\(units.energyName) left this week").font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                SideGap()
                Text(FoodModel.bankText(bank.banked, units: units)).font(.caption).foregroundStyle(Theme.text2)
            }
            weekChart(bank).padding(.vertical, 10)
            ForEach(bank.rows.indices, id: \.self) { index in
                let row = bank.rows[index]
                Rectangle().fill(Theme.line).frame(height: 1)
                RowView(item: RowItem(row.label, sub: row.sub, value: row.value, emphasised: row.emphasised))
            }
        }
    }

    /// Each day's food against the goal line; today's bar shows the room left to its allowance.
    private func weekChart(_ bank: FoodModel.Bank) -> some View {
        Chart {
            ForEach(bank.bars.indices, id: \.self) { index in
                let bar = bank.bars[index]
                let eaten = bar.eaten ?? 0
                if bar.isToday && bank.allowance > eaten {
                    BarMark(x: .value("Day", bar.label), yStart: .value("kcal", eaten), yEnd: .value("kcal", bank.allowance), width: .ratio(0.64))
                        .cornerRadius(3)
                        .foregroundStyle(Theme.food.opacity(0.18))
                }
                BarMark(x: .value("Day", bar.label), yStart: .value("kcal", 0), yEnd: .value("kcal", eaten), width: .ratio(0.64))
                    .cornerRadius(3)
                    .foregroundStyle((eaten > bank.goal ? Theme.yellow : Theme.food).opacity(bar.isToday ? 0.55 : 1))
            }
            RuleMark(y: .value("Goal", bank.goal))
                .foregroundStyle(Theme.text2)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("goal \(units.energyText(bank.goal))").font(.system(size: 11)).foregroundStyle(Theme.text2)
                }
            if let bar = bank.bars.first(where: { $0.label == chosenBar }), let eaten = bar.eaten {
                readingRule(x: bar.label, ChartBubble(value: units.energyText(eaten), unit: units.energyName, when: bar.label))
            }
        }
        .chartXSelection(value: $chosenBar)
        .sensoryFeedback(.selection, trigger: chosenBar)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.system(size: 11)).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 120)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityLabel("Calories each day this week against the goal")
    }
}
