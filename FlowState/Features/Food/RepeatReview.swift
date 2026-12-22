import SwiftUI

struct RepeatRequest: Identifiable {
    let id = UUID()
    let entries: [FoodEntry]
    let day: Day
    let slot: MealSlot?
}

struct RepeatSheet: View {
    let data: ScreenData
    let request: RepeatRequest
    let done: ([FoodEntry]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RepeatReview(data: data, request: request) { entries in
                dismiss()
                done(entries)
            }.toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

/// Keep the original nutrient snapshot even if the food was edited or deleted.
struct RepeatPortion: Identifiable {
    let id = UUID()
    let original: FoodEntry
    var amount: String
    var measure: FoodMeasure?
    let measures: [FoodMeasure]
    var slot: MealSlot

    init(_ entry: FoodEntry, choices: [FoodMeasure]? = nil, blank: Bool = false) {
        original = entry
        slot = entry.slot
        measure = entry.measure
        measures = choices ?? [entry.measure].compactMap { $0 }
        amount = blank ? "" : FoodForm.amountText(entry.amount / (entry.measure?.amount ?? 1))
    }

    var result: FoodEntry? {
        guard let count = FoodForm.number(amount), count > 0, original.amount > 0 else { return nil }
        let base = measure == original.measure && amount == FoodForm.amountText(original.amount / (measure?.amount ?? 1))
            ? original.amount : OwnUnits.base(count, measure)
        guard base.isFinite, base > 0 else { return nil }
        var entry = original
        entry.slot = slot
        entry.amount = base
        entry.measure = measure
        entry.nutrients = original.nutrients.scaled(by: base / original.amount)
        return entry
    }

    mutating func changeUnit(_ new: FoodMeasure?) {
        if let base = result?.amount { amount = FoodForm.amountText(base / (new?.amount ?? 1)) }
        measure = new
    }
}

struct RepeatReview: View {
    let data: ScreenData
    let request: RepeatRequest
    let done: ([FoodEntry]) -> Void
    @State private var rows: [RepeatPortion]
    @State private var destination: MealSlot
    @State private var foods: [Food] = []
    @State private var search = ""
    @State private var adding = false
    @State private var saved = false

    init(data: ScreenData, request: RepeatRequest, done: @escaping ([FoodEntry]) -> Void) {
        self.data = data
        self.request = request
        self.done = done
        _rows = State(initialValue: request.entries.map { RepeatPortion($0) })
        _destination = State(initialValue: request.slot ?? .breakfast)
    }

    var body: some View {
        let entries = rows.compactMap(\.result)
        Form {
            Section(Format.dayTitle(request.day, today: Day(.now))) {
                if request.slot != nil { slotPicker($destination) }
                ForEach($rows) { $row in
                    portion($row)
                }
                Button("Add another item", systemImage: "plus") {
                    foods = data.myFoods()
                    search = ""
                    adding = true
                }
            }.listRowBackground(Theme.surface)
            if let error = data.error { Text(error).foregroundStyle(Theme.red) }
        }
        .flowPage().navigationTitle("Review portions").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button(request.slot == nil ? "Log selected foods" : "Log " + destination.title.lowercased()) {
                guard !saved, let made = data.repeatEntries(entries, slot: request.slot == nil ? nil : destination, on: request.day) else { return }
                saved = true
                done(made)
            }
            .buttonStyle(.borderedProminent).tint(Theme.accent).foregroundStyle(Theme.page).controlSize(.large)
            .disabled(saved || entries.isEmpty || entries.count != rows.count || data.preferences.gentle)
            .padding().frame(maxWidth: .infinity).background(Theme.page)
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                List {
                    ForEach(foods.filter { search.isEmpty || FoodPicker.matches(search, $0.name) }) { food in
                        Button(food.name) { append(food) }
                    }
                    if foods.isEmpty { Text("Save a food in My foods to add it here.") }
                }.searchable(text: $search).navigationTitle("My foods")
                    .toolbar { Button("Cancel") { adding = false } }
            }
        }
    }

    private func slotPicker(_ slot: Binding<MealSlot>) -> some View {
        Picker("Meal", selection: slot) {
            ForEach(MealSlot.allCases, id: \.self) { Text($0.title).tag($0) }
        }
    }

    private func portion(_ item: Binding<RepeatPortion>) -> some View {
        let row = item.wrappedValue
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(row.original.name).font(.headline)
                Spacer()
                Button { rows.removeAll { $0.id == row.id } } label: { Image(systemName: "minus.circle") }
                    .accessibilityLabel("Omit " + row.original.name).buttonStyle(.borderless)
            }
            if request.slot == nil { slotPicker(item.slot) }
            HStack {
                TextField("Amount", text: item.amount).keyboardType(.decimalPad)
                    .accessibilityLabel("Amount of " + row.original.name).textFieldStyle(.roundedBorder)
                let unit = FoodModel.unitName(row.original.unit)
                if row.measures.isEmpty { Text(unit) }
                else {
                    Menu(row.measure?.name ?? unit) {
                        Button(unit) { item.wrappedValue.changeUnit(nil) }
                        ForEach(row.measures, id: \.self) { choice in
                            Button(choice.name) { item.wrappedValue.changeUnit(choice) }
                        }
                    }
                }
                if row.measure != nil || row.original.unit == .piece || row.original.unit == .portion {
                    Stepper("Count", onIncrement: { step(item, 1) }, onDecrement: { step(item, -1) }).labelsHidden()
                }
            }
            if row.result == nil { Text("Enter an amount above zero.").font(.caption) }
        }.padding(.vertical, 4)
    }

    private func step(_ item: Binding<RepeatPortion>, _ delta: Double) {
        let value = (FoodForm.number(item.wrappedValue.amount) ?? 0) + delta
        if value > 0 { item.wrappedValue.amount = FoodForm.amountText(value) }
    }

    private func append(_ food: Food) {
        let start = OwnUnits.start(food, last: nil)
        let amount = OwnUnits.base(start.count, start.measure)
        let entry = FoodEntry(id: UUID(), day: request.day, slot: destination, group: "", foodID: food.id,
                              name: food.name, amount: amount, unit: food.unit, nutrients: food.nutrients(amount: amount),
                              eatenAt: .now, loggedAt: .now, revision: 1, healthRevision: nil, measure: start.measure)
        rows.append(RepeatPortion(entry, choices: OwnUnits.loggingMeasures(food), blank: FoodPicker.loggingAmount(food, last: nil) == nil))
        adding = false
    }
}
