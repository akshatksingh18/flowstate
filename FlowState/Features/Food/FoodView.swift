import Charts
import SwiftUI

/// The Food tab: one day's diary against the goal, the ways to add food and the calories burned,
/// then under This week the calorie bank and the goal check-in. Each meal's + adds food to it, its ••• copies an earlier day's, saves,
/// edits or deletes it, and tapping a logged line edits that line. Cooked dishes with portions left show
/// after the meals, and water with its two buttons below them. An empty day offers an earlier one to copy,
/// and what one tap logged can be undone.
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
        var draft: MealDraft?

        /// The one the demo page asks for.
        static var demo: Adding? {
            switch DemoMode.page {
            case "add-breakfast", "add-two", "usual-portion", "add-portion", "add-label", "add-empty-portion":
                Adding(start: .search, slot: .breakfast)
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

    @State var previewBank = DemoMode.page == "budget-preview"
    @State private var drafts: [MealDraft] = []
    @State private var recipes: [Recipe] = []
    @State private var insights = ["nutrition", "how", "check-in-how"].contains(DemoMode.page ?? "") || DemoMode.scroll == .marker("bank")
    @Environment(\.tabStarts) private var starts
    /// Nil is today.
    @State private var chosenDay: Day?
    /// The day under a finger on the week's calorie chart, by its label.
    @State var chosenBar: String?
    @State var model: FoodModel?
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
    @State private var repeatRequest: RepeatRequest?
    /// Earlier days to copy whole, offered while this one is empty.
    @State private var pastDays: [FoodPicker.PastDay] = []
    /// Every day with food, for the week strip's marks.
    @State private var foodDays: Set<Day> = []
    @State private var copyingDay = DemoMode.page == "copy-day"
    @State private var toast: UndoToast?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Food").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                            Spacer()
                            if model?.bank != nil && !data.preferences.quiet {
                                Button("Budget", systemImage: "slider.horizontal.3") { previewBank = true }
                            }
                        }
                        DetailSection(Format.dayTitle(day, today: Day(.now)), symbol: "calendar", expanded: DemoMode.page == "food-month") {
                            FoodWeekStrip(day: $chosenDay.orToday, foodDays: foodDays, history: sync.history, weekday: data.preferences.weekday)
                            if !data.preferences.gentle && !data.preferences.partial(day) { PartialDayToggle(data: data, day: day) }
                        }
                        if data.preferences.gentle {
                            MealNotesPanel(data: data, day: day, toast: $toast)
                        } else if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                        if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 24)
                }
                .task { await DemoMode.scrollToMarker(proxy) }
            }
            .tabPage()
            .undoToast($toast)
            .onChange(of: starts) { chosenDay = nil; insights = false }
            .onChange(of: LaunchRequest.shared.onScreen, initial: true) {
                let asked: Adding
                switch LaunchRequest.shared.onScreen {
                case .scan: asked = Adding(start: .scan)
                case .meal(let text): asked = Adding(start: .search, text: text)
                default: return
                }
                LaunchRequest.shared.onScreen = nil
                chosenDay = nil
                insights = false
                adding = asked
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { QuickLog(data: data, sync: sync, day: day) } }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .toolbar {
                ToolbarItem(placement: .principal) { MomentButton() }
                if !data.preferences.gentle {
                    ToolbarItem(placement: .topBarTrailing) { Button("Goal") { editingGoal = true } }
                }
            }
            .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) {
                if data.preferences.gentle {
                    model = nil
                    diary = nil
                    foodDays = Set(data.personalNotes().filter { $0.category == .meal }.map(\.day))
                    return
                }
                let loaded = data.diary(on: day, profile: sync.profile, history: sync.history)
                diary = loaded
                model = FoodModel.make(loaded, today: Day(.now), units: units)
                past = data.pastMeals(before: day)
                pastDays = loaded.entries.isEmpty ? data.pastDays(before: day) : []
                foodDays = data.foodDays()
                pots = day == Day(.now) ? data.pots(now: .now) : []
                recipes = data.recipes()
                drafts = data.mealDrafts()
                openDemoSheet()
            }
            .sheet(isPresented: $previewBank) {
                if let diary, let bank = diary.bank { BudgetPreview(data: data, diary: diary, bank: bank) }
            }
            .sheet(item: $adding) { adding in
                let date = adding.draft?.day ?? day
                FoodAddView(data: data, day: date, start: adding.start, slot: adding.slot,
                            left: data.left(on: date), text: adding.text, draft: adding.draft)
            }
            .sheet(item: $cooking) { cooking in
                RecipeSheet(data: data, recipe: cooking.recipe, day: day, left: left)
            }
            .sheet(item: $copying) { copying in
                CopyMealView(data: data, slot: copying.slot, day: day, past: past[copying.slot] ?? [], done: repeated)
            }
            .sheet(isPresented: $copyingDay) {
                CopyDayView(data: data, past: pastDays, destination: day, done: repeated)
            }
            .sheet(item: $repeatRequest) { request in
                RepeatSheet(data: data, request: request, done: repeated)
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

    var day: Day { chosenDay ?? Day(.now) }

    var units: Units { data.preferences.units }

    /// Remaining allowance after the current day’s bank share and logged food.
    var left: (kcal: Double?, protein: Double?) {
        data.left(on: day)
    }

    @ViewBuilder
    private func content(_ model: FoodModel) -> some View {
        if data.preferences.partial(day) {
            PartialDayToggle(data: data, day: day)
        } else if !data.preferences.quiet {
            top(model)
        }
        if !insights {
            addButtons
            if !drafts.isEmpty {
                DraftList(data: data, drafts: drafts) { draft in
                    adding = Adding(start: .search, slot: draft.slot, draft: draft)
                }
            }
            if !data.preferences.quiet {
                DetailSection("Macros", symbol: "chart.bar") { macroStrip(model) }
            }
        }
        Picker("Food view", selection: $insights) {
            Text("Meals").tag(false)
            Text("Nutrition").tag(true)
        }.pickerStyle(.segmented)
        if insights {
            if data.preferences.quiet {
                Text("Quiet mode is on. Open nutrition details to see all values.").foregroundStyle(Theme.text2)
                DetailSection("Show nutrition values", symbol: "eye") { nutrition(model) }
            } else { nutrition(model) }
        } else { meals(model) }
    }

    @ViewBuilder
    private func meals(_ model: FoodModel) -> some View {
        if !recipes.isEmpty || model.dinner != nil {
            DinnerIdeas(data: data, day: day, recipes: recipes, model: model, units: units, quiet: data.preferences.quiet,
                        open: { cooking = Cooking(recipe: $0) }, logged: repeated)
        }
        if !pastDays.isEmpty { copyDay }

        ForEach(model.meals.indices, id: \.self) { index in
            mealPanel(model.meals[index])
        }

        if !pots.isEmpty && !data.preferences.quiet {
            FridgePanel(pots: pots, units: units, open: { cooking = Cooking(recipe: $0.recipe) }, take: takePot, finish: finishPot)
        }

        WaterPanel(data: data, day: day, units: units, toast: $toast).id("water")

    }

    @ViewBuilder
    private func nutrition(_ model: FoodModel) -> some View {
        nutrients(model)
        DetailSection("Nutrition & energy", symbol: "chart.bar", expanded: DemoMode.page == "nutrition") {
            if let window = diary?.window { EatingWindowPanel(week: window, isToday: day == Day(.now)) }
            if let protein = model.proteinMeals { ProteinMealsPanel(meals: protein, isToday: day == Day(.now)).id("protein") }
            CaloriesBurnedPanel(model: model, units: units).id("burned")
            SourceLink {
                NumberSource(title: "Calories burned", kind: "Estimated",
                             explanation: "FlowState combines your profile and weight with rest, movement, workouts and digestion. Food and weight history can calibrate the estimate. It doesn’t set your food allowance.",
                             coverage: SourceCoverage(end: day, days: 1, values: model.burned == nil ? [] : [day]),
                             syncDate: sync.lastSync)
            }
        }

        // The week's parts after the day's: the bank and the goal check-in.
        if model.bank != nil || diary?.checkIn != nil {
            Text("This week").font(Theme.font(22, weight: .bold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
        }
        if let bank = model.bank {
            bankCard(bank).id("bank")
            self.bank(bank)
        }

        if let checkIn = diary?.checkIn, let mass = diary?.mass {
            CheckInPanel(words: CheckInWords.make(checkIn, mass: mass, units: units), how: CheckInWords.how(checkIn, mass: mass, units: units),
                         use: { useCheckIn(checkIn) }, dismiss: { data.dismiss(checkIn) })
        }

        HowLink(how: .food(spread: diary?.spread ?? .even))
    }

    private var addButtons: some View {
        SideBySide(spacing: 10, from: .xxLarge) {
            Button { adding = Adding(start: .search) } label: {
                Label("Add food", systemImage: "plus")
                    .font(Theme.font(16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Theme.page)
                    .background(Capsule().fill(Theme.accent))
            }
            .buttonStyle(.plain)
            Button { adding = Adding(start: .scan) } label: {
                Label("Scan", systemImage: "barcode.viewfinder")
                    .frame(minWidth: 92, minHeight: 50)
            }.buttonStyle(.plain)
            Menu {
                Button("My foods", systemImage: "fork.knife") { adding = Adding(start: .myFoods) }
                Button("Saved meals", systemImage: "bookmark") { adding = Adding(start: .meals) }
            } label: {
                Image(systemName: "bookmark").frame(width: 48, height: 48).background(Circle().fill(Theme.surfaceHigh))
            }.accessibilityLabel("My foods and saved meals")
        }
    }

    /// One meal: + adds food to it, ••• copies an earlier day's, saves, edits or deletes it, each line
    /// opens its entries.
    private func mealPanel(_ meal: FoodModel.Meal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SideBySide(spacing: 0) {
                    Text(meal.title).font(Theme.font(17, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    SideGap()
                    if !data.preferences.quiet && meal.kcal > 0 {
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
                        RowView(item: RowItem(line.label, sub: line.sub, value: data.preferences.quiet ? nil : line.kcal.map { units.energyText($0) } ?? "—",
                                              unit: data.preferences.quiet ? nil : units.energyName))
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

    private func repeated(_ entries: [FoodEntry]) {
        _ = offerUndo(entries, "Food added")
    }

    /// Offered while the day is empty.
    private var copyDay: some View {
        let last = pastDays.first { $0.day == day.adding(days: -1) }
        return VStack(alignment: .leading, spacing: 0) {
            if let last {
                let name = FoodModel.dayName(last.day, today: Day(.now))
                Panel(flush: true) {
                    AddRow(item: RowItem("Review \(name)", sub: FoodModel.mealNames(last.entries),
                                         value: data.preferences.quiet ? nil : last.nutrients.energy.map { units.energyText($0) }, unit: data.preferences.quiet ? nil : units.energyName),
                           name: "Review \(name)") { repeatRequest = RepeatRequest(entries: last.entries, day: day, slot: nil) }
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

    private func useCheckIn(_ checkIn: GoalCheckIn) {
        guard let undo = data.use(checkIn, on: day), let suggested = checkIn.suggested else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: "Food goal set to \(units.energyText(suggested)) \(units.energyName)", undo: undo)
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

    private func openDemoSheet() {
        if DemoMode.page == "repeat-review", repeatRequest == nil, let last = past[.breakfast]?.first {
            repeatRequest = RepeatRequest(entries: last.entries, day: day, slot: .breakfast)
        }
        guard DemoMode.page == "portion", cooking == nil, let pot = pots.first else { return }
        cooking = Cooking(recipe: pot.recipe)
    }

    private func offerUndo(_ made: [FoodEntry]?, _ what: String) -> Bool {
        guard let made else {
            Haptics.refused()
            return false
        }
        Haptics.saved()
        let text = data.preferences.quiet ? what : FoodModel.toast(what, NutrientTotals(made.map(\.nutrients)).total, units: units)
        toast = UndoToast(text: text) { [data] in data.delete(made) }
        return true
    }

    private func mealMenu(_ meal: FoodModel.Meal) -> some View {
        Menu {
            if let last = past[meal.slot]?.first {
                if last.day == day.adding(days: -1) {
                    let source = FoodModel.dayName(last.day, today: Day(.now))
                    Button { repeatRequest = RepeatRequest(entries: last.entries, day: day, slot: meal.slot) } label: {
                        Label("Review \(source)’s \(meal.slot.title.lowercased())", systemImage: "doc.on.doc")
                    }
                    Button("Quick copy \(source) as is", systemImage: "bolt") {
                        _ = offerUndo(data.repeatEntries(last.entries, slot: meal.slot, on: day), "Meal copied")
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
}
