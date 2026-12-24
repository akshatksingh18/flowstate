import SwiftUI

/// Quick add: calories, and protein, carbs and fat if known, logged into the meal without making a
/// food first; for a restaurant meal or a label seen once. The entry edits and deletes like any other.
struct QuickAddView: View {
    let data: ScreenData
    let day: Day
    let slot: MealSlot
    /// The day's kcal and protein left before this.
    let left: (kcal: Double?, protein: Double?)
    let onDone: () -> Void

    @State private var name = ""
    @State private var fields: [Nutrient: String]
    @State private var tried = false
    @FocusState private var focused: Nutrient?

    /// `energy` is kcal typed in the search field, filled in.
    init(data: ScreenData, day: Day, slot: MealSlot, energy: Double? = nil, left: (kcal: Double?, protein: Double?),
         onDone: @escaping () -> Void) {
        self.data = data
        self.day = day
        self.slot = slot
        self.left = left
        self.onDone = onDone
        _fields = State(initialValue: energy.map { [.energy: FoodForm.text(data.preferences.units.energy.value(fromKilocalories: $0))] } ?? [:])
    }

    var body: some View {
        Form {
            Section {
                ForEach(QuickAddForm.fields.indices, id: \.self) { index in
                    let field = QuickAddForm.fields[index]
                    HStack {
                        Text(field.0 == .energy ? "\(field.1) (required)" : field.1).lineLimit(1).fixedSize()
                        TextField("—", text: binding(field.0))
                            .accessibilityLabel(field.1)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                            .focused($focused, equals: field.0)
                        Text(FoodForm.unitName(field.0, units: units)).foregroundStyle(Theme.text2).frame(minWidth: 34, alignment: .leading)
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if tried, !problems.isEmpty {
                        Text(problems.joined(separator: " ")).foregroundStyle(Theme.red)
                    }
                    if let note = QuickAddForm.macroNote(fields, units: units) {
                        Text(note).foregroundStyle(Theme.text2)
                    }
                    if let leaves { Text(leaves).foregroundStyle(Theme.text2) }
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                TextField(FoodLog.quickAddName, text: $name)
            } header: {
                Text("Name (optional)")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button(action: add) {
                    Text(FoodModel.addTitle(slot)).font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
                }
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .keepsTyping([name] + QuickAddForm.fields.map { fields[$0.0] ?? "" })
        .navigationTitle("Quick add")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // The first empty field takes focus once the page has settled.
            try? await Task.sleep(for: .milliseconds(400))
            focused = (fields[.energy] ?? "").isEmpty ? .energy : .protein
        }
    }

    private var units: Units { data.preferences.units }

    private var problems: [String] { QuickAddForm.problems(fields) }

    private func binding(_ nutrient: Nutrient) -> Binding<String> {
        Binding(get: { fields[nutrient] ?? "" }, set: { fields[nutrient] = $0 })
    }

    /// "1,204 kcal and 40 g protein left today" once calories are typed; nil without a goal.
    private var leaves: String? {
        guard let adds = QuickAddForm.nutrients(fields, units: units) else { return nil }
        return FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: adds, isToday: day == Day(.now), units: units)
    }

    private func add() {
        tried = true
        guard let nutrients = QuickAddForm.nutrients(fields, units: units) else {
            Haptics.refused()
            return
        }
        guard data.quickAdd(nutrients, name: name, slot: slot, on: day) != nil else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        onDone()
    }
}
