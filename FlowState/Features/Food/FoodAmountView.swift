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
    let onDone: () -> Void

    @State private var text: String
    @State private var slot: MealSlot
    @State private var day: Day
    @State private var confirmDelete = false
    @FocusState private var focused: Bool

    /// `slot` is the meal the food goes into; without one, the meal for the time of day.
    init(data: ScreenData, mode: Mode, day: Day, slot: MealSlot? = nil, left: (kcal: Double?, protein: Double?),
         onDone: @escaping () -> Void) {
        self.data = data
        self.mode = mode
        shownDay = day
        self.onDone = onDone
        switch mode {
        case .log(let food, let last):
            self.left = left
            _text = State(initialValue: FoodForm.text(FoodPicker.defaultAmount(food, last: last)))
            _slot = State(initialValue: slot ?? FoodPicker.slot(at: .now))
            _day = State(initialValue: day)
        case .edit(let entry):
            // The entry is already in the day's totals; count from before it.
            self.left = (left.kcal.map { $0 + (entry.nutrients.energy ?? 0) }, left.protein.map { $0 + (entry.nutrients.protein ?? 0) })
            _text = State(initialValue: FoodForm.text(entry.amount))
            _slot = State(initialValue: entry.slot)
            _day = State(initialValue: entry.day)
        }
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Amount", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($focused)
                        .font(Theme.number(22, weight: .bold))
                    Text(unitName).foregroundStyle(Theme.text2)
                }
                if !quickPicks.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(quickPicks.indices, id: \.self) { index in
                            let pick = quickPicks[index]
                            Button {
                                text = FoodForm.text(pick.amount)
                                focused = false
                            } label: {
                                VStack(spacing: 1) {
                                    Text(pick.label).font(Theme.font(12, weight: .semibold))
                                    Text(FoodModel.amount(pick.amount, unit)).font(Theme.font(11)).foregroundStyle(Theme.text2)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            } header: {
                Text(name)
            } footer: {
                if amount == nil { Text("Type an amount above zero.").foregroundStyle(Theme.red) }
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
                .disabled(amount == nil)
                if isEditing {
                    Button("Delete \(name)", role: .destructive) { confirmDelete = true }.frame(maxWidth: .infinity)
                }
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle(isEditing ? "Edit amount" : "Amount")
        .navigationBarTitleDisplayMode(.inline)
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

    private var unitName: String {
        switch unit {
        case .gram: "g"
        case .milliliter: "ml"
        case .piece: "pieces"
        case .portion: "portions"
        }
    }

    private var amount: Double? {
        FoodForm.number(text).flatMap { $0 > 0 ? $0 : nil }
    }

    private var quickPicks: [(label: String, amount: Double)] {
        guard case .log(let food, let last) = mode else { return [] }
        return FoodPicker.quickAmounts(food, last: last).map { value in
            if value == food.servingAmount { return (food.servingLabel.isEmpty ? "Serving" : food.servingLabel, value) }
            if value == last { return ("Last time", value) }
            return ("On the label", value)
        }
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
        [adds.protein, adds.carbs, adds.fat, adds.fiber].map { $0.map { "\(Format.number($0)) g" } ?? "—" }.joined(separator: " · ")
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
        case .log(let food, _): data.log(food, amount: amount, slot: slot, on: day)
        case .edit(let entry): data.update(entry, amount: amount, slot: slot, day: day)
        }
        if saved {
            Haptics.saved()
            onDone()
        }
    }
}
