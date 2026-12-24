import SwiftUI

/// How much was eaten: a number in the food's unit with quick picks, what it adds, what it
/// leaves of the day's goal, and the meal and day it goes into. Also edits a logged entry.
struct FoodAmountView: View {
    enum Mode {
        case log(Food, last: Double?)
        case edit(FoodEntry)
    }

    let data: ScreenData
    let mode: Mode
    /// The day the caller shows, and its kcal and protein left before this view's changes.
    let shownDay: Day
    let left: (kcal: Double?, protein: Double?)
    let onEditFood: (() -> Void)?
    let onDone: () -> Void

    @State private var text: String
    /// The food's own unit the amount is typed in; nil is the food's unit.
    @State private var measure: FoodMeasure?
    @State private var slot: MealSlot
    @State private var day: Day
    @State private var history: [FoodEntry] = []
    @State private var confirmDelete = false
    @State private var repeatRequest: RepeatRequest?

    /// `slot` is the meal the food goes into; without one, the meal for the time of day.
    init(data: ScreenData, mode: Mode, day: Day, slot: MealSlot? = nil, left: (kcal: Double?, protein: Double?),
         onEditFood: (() -> Void)? = nil,
         onDone: @escaping () -> Void) {
        self.data = data
        self.mode = mode
        shownDay = day
        self.onEditFood = onEditFood
        self.onDone = onDone
        switch mode {
        case .log(let food, let last):
            self.left = left
            let start = OwnUnits.start(food, last: last)
            _measure = State(initialValue: start.measure)
            _text = State(initialValue: FoodPicker.loggingAmount(food, last: last) == nil ? "" : AmountField.typed(start.count))
            _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
            _day = State(initialValue: day)
        case .edit(let entry):
            // The entry is already in the day's totals; count from before it.
            self.left = (left.kcal.map { $0 + (entry.nutrients.energy ?? 0) }, left.protein.map { $0 + (entry.nutrients.protein ?? 0) })
            _measure = State(initialValue: entry.measure)
            _text = State(initialValue: FoodForm.text(entry.measure.map { entry.amount / $0.amount } ?? entry.amount))
            _slot = State(initialValue: entry.slot)
            _day = State(initialValue: entry.day)
        }
    }

    var body: some View {
        Form {
            Section {
                if !measures.isEmpty {
                    Picker("Unit", selection: Binding(get: { measure }, set: switchUnit)) {
                        Text(FoodModel.unitTitle(unit)).tag(FoodMeasure?.none)
                        ForEach(measures, id: \.self) { Text($0.count(2).dropFirst(2).capitalized).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                }
                AmountField(text: $text, unitName: measure.map { typed == 1 ? $0.name : String($0.count(2).dropFirst(2)) } ?? FoodModel.unitName(unit, count: typed),
                            picks: quickPicks, focusWhenEmpty: !isEditing)
                if let portions {
                    SideBySide(spacing: 12, from: .xxLarge) {
                        portion("Usually", portions.usual)
                        if portions.last != portions.usual { portion("Last time", portions.last) }
                    }
                }
            } header: {
                Text(name + " · How much did you eat?")
                    .task(id: day) {
                        guard case .log(let food, _) = mode, !data.preferences.gentle else { return }
                        history = data.read("Recent portions") { context -> [FoodEntry] in
                            guard try !RecipeLog(context: context).recipes().contains(where: { $0.foodID == food.id }) else { return [] }
                            return try FoodLog(context: context, calendar: .current).entries(endingOn: day, days: 56)
                                .filter { $0.foodID == food.id }
                        } ?? []
                    }
            } footer: {
                if amount == nil {
                    Text("Type an amount above zero.").foregroundStyle(Theme.red)
                } else if let measure, let amount {
                    Text("\(measure.count(typed ?? 0)) is \(FoodModel.amount(amount, unit)).").foregroundStyle(Theme.text2)
                } else if case .log(let food, _) = mode, let amount, let serving = food.servingAmount, serving > 0 {
                    Text("\(FoodMeasure.number(amount / serving)) serving\(amount == serving ? "" : "s")")
                        .foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                RowView(item: RowItem("Calories", value: adds.energy.map { units.energyText($0) } ?? "—", unit: units.energyName, emphasised: true))
                RowView(item: RowItem("Protein · carbs · fat · fibre", value: macros))
            } header: {
                Text("This adds")
            } footer: {
                if let leaves { Text(leaves).foregroundStyle(Theme.text2) }
            }
            .listRowBackground(Theme.surface)

            Section {
                Picker("Meal", selection: $slot) {
                    ForEach(MealSlot.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Day", selection: Binding(get: { day.start() }, set: { day = Day($0) }), in: ...Date.now,
                           displayedComponents: .date)
            }
            .listRowBackground(Theme.surface)

            Section {
                Button(action: save) {
                    Text(isEditing ? "Save" : FoodModel.addTitle(slot)).font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).tint(Theme.accent).foregroundStyle(Theme.page)
                .disabled(amount == nil)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                if let onEditFood {
                    Button("Edit saved food", action: onEditFood)
                        .frame(maxWidth: .infinity)
                }
                if case .edit(let entry) = mode {
                    Button("Add again today") {
                        repeatRequest = RepeatRequest(entries: [entry], day: Day(.now), slot: entry.slot)
                    }
                    .frame(maxWidth: .infinity)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    Button("Delete \(name)", role: .destructive) { confirmDelete = true }
                        .foregroundStyle(Theme.red).frame(maxWidth: .infinity)
                }
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle(isEditing ? "Edit amount" : "Log portion")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $repeatRequest) { request in
            RepeatSheet(data: data, request: request) { _ in Haptics.saved(); onDone() }
        }
        .confirmationDialog("Delete \(name) from \(slot.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if case .edit(let entry) = mode, data.delete([entry]) { onDone() }
            }
        }
    }

    private var units: Units { data.preferences.units }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var name: String {
        switch mode {
        case .log(let food, _): food.brand.isEmpty ? food.name : "\(food.name) · \(food.brand)"
        case .edit(let entry): entry.name
        }
    }

    private var unit: FoodUnit {
        switch mode {
        case .log(let food, _): food.unit
        case .edit(let entry): entry.unit
        }
    }

    /// The typed number, in the unit shown.
    private var typed: Double? {
        FoodForm.number(text).flatMap { $0 > 0 ? $0 : nil }
    }

    /// The typed amount in the food's unit.
    private var amount: Double? {
        typed.map { OwnUnits.base($0, measure) }.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }

    /// The units it can be typed in besides the food's: the food's own, or the one an entry was logged in.
    private var measures: [FoodMeasure] {
        switch mode {
        case .log(let food, _): OwnUnits.loggingMeasures(food)
        case .edit(let entry): [entry.measure].compactMap { $0 }
        }
    }

    private func switchUnit(_ next: FoodMeasure?) {
        if let typed { text = AmountField.typed(OwnUnits.convert(typed, from: measure, to: next, unit: unit)) }
        measure = next
    }

    private var portions: FoodPicker.Portions? {
        guard case .log(let food, _) = mode, !data.preferences.gentle else { return nil }
        return FoodPicker.Portions.learn(history, food: food, slot: slot, through: day, preferences: data.preferences)
    }

    private func portion(_ title: String, _ base: Double) -> some View {
        Button {
            measure = nil
            text = AmountField.typed(base)
        } label: {
            VStack(alignment: .leading) {
                Text(title).font(.caption)
                Text(FoodModel.amount(base, unit)).font(.headline)
            }.frame(maxWidth: .infinity, minHeight: 44)
        }.buttonStyle(.bordered).accessibilityHint("Use this amount in \(slot.title)")
    }

    private var quickPicks: [AmountPick] {
        guard case .log(let food, let last) = mode else { return [] }
        var picks = if let measure {
            OwnUnits.counts.map { AmountPick(label: FoodMeasure.number($0), sub: FoodModel.amount(OwnUnits.base($0, measure), unit), amount: $0) }
        } else {
            AmountField.picks(food, last: portions == nil ? last : nil)
        }
        // The amount that uses up today's calories, while adding to today.
        if day == shownDay, shownDay == Day(.now), let fit = OwnUnits.fitting(food, kcalLeft: left.kcal, measure: measure) {
            picks.append(AmountPick(label: "What\u{2019}s left", sub: measure.map { $0.count(fit) } ?? FoodModel.amount(fit, unit), amount: fit))
        }
        return picks
    }

    /// What the typed amount adds; nothing while the field is blank.
    private var adds: Nutrients {
        guard let amount else { return Nutrients() }
        switch mode {
        case .log(let food, _): return food.nutrients(amount: amount)
        case .edit(let entry): return entry.amount > 0 ? entry.nutrients.scaled(by: amount / entry.amount) : entry.nutrients
        }
    }

    private var macros: String {
        let grams = [adds.protein, adds.carbs, adds.fat, adds.fiber].map { $0.map { "\(Format.number($0)) g" } ?? "—" }.joined(separator: " · ")
        return adds.caffeine.map { $0 > 0 ? "\(grams) · \(Format.number($0)) mg caffeine" : grams } ?? grams
    }

    /// "Leaves 812 kcal and 40 g protein for today.", for the day the caller shows.
    private var leaves: String? {
        guard day == shownDay, amount != nil else { return nil }
        let which = shownDay == Day(.now) ? "today" : "that day"
        let kcal = left.kcal.map { $0 - (adds.energy ?? 0) }
        let protein = left.protein.map { $0 - (adds.protein ?? 0) }
        var sentences: [String] = []
        switch (kcal, protein) {
        case let (kcal?, protein?) where kcal >= 0 && protein > 0:
            sentences.append("Leaves \(units.energyText(kcal)) \(units.energyName) and \(Format.number(protein)) g protein for \(which).")
        default:
            if let kcal {
                sentences.append(kcal >= 0 ? "Leaves \(units.energyText(kcal)) \(units.energyName) for \(which)."
                    : "Goes \(units.energyText(-kcal)) \(units.energyName) over the goal for \(which).")
            }
            if let protein {
                sentences.append(protein > 0 ? "\(Format.number(protein)) g protein still to go." : "Meets the protein goal.")
            }
        }
        return sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }

    private func save() {
        guard let amount else { return }
        let saved = switch mode {
        case .log(let food, _): data.log(food, amount: amount, measure: measure, slot: slot, on: day)
        case .edit(let entry): data.update(entry, amount: amount, measure: measure, slot: slot, day: day)
        }
        if saved {
            Haptics.saved()
            onDone()
        }
    }
}
