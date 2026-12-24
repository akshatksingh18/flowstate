import SwiftUI

/// The daily goal: calories and grams, the macros' energy checked against the calories, and the
/// maintenance estimate for reference. A new goal starts today; past days keep theirs.
struct GoalEditorView: View {
    let data: ScreenData
    /// The current targets, to pre-fill.
    let current: Nutrients?
    /// Today's maintenance estimate, kcal.
    let maintenance: Double?
    /// The learned calories, kcal, shown instead of the estimate.
    let learned: Double?
    let onDone: () -> Void

    @State private var fields: [Nutrient: String]
    @State private var tried = false

    init(data: ScreenData, current: Nutrients?, maintenance: Double?, learned: Double? = nil, onDone: @escaping () -> Void) {
        self.data = data
        self.current = current
        self.maintenance = maintenance
        self.learned = learned
        self.onDone = onDone
        _fields = State(initialValue: FoodForm.fields(current ?? Nutrients(), units: data.preferences.units))
    }

    var body: some View {
        Form {
            Section {
                ForEach(FoodForm.nutrientFields.indices, id: \.self) { index in
                    let field = FoodForm.nutrientFields[index]
                    HStack {
                        Text(field.1)
                        TextField("—", text: Binding(get: { fields[field.0] ?? "" }, set: { fields[field.0] = $0 }))
                            .accessibilityLabel(field.1)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text(field.0 == .energy ? units.energyName : "g").foregroundStyle(Theme.text2).frame(minWidth: 34, alignment: .leading)
                    }
                }
            } header: {
                Text("Daily targets")
            } footer: {
                Text(footer).foregroundStyle(invalid.isEmpty ? Theme.text2 : Theme.red)
            }
            .listRowBackground(Theme.surface)

            Section {
                LabeledContent("Starts", value: "Today")
            } footer: {
                Text("Past days keep the goal they had.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            Section("For reference") {
                RowView(item: .caloriesBurned(learned: learned, estimate: maintenance, units: units))
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .keepsTyping(fields)
        .navigationTitle("Goal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onDone) }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    tried = true
                    guard invalid.isEmpty else { return }
                    if data.setGoal(targets, from: Day(.now)) { onDone() }
                }
            }
        }
    }

    private var units: Units { data.preferences.units }

    private var targets: Nutrients { FoodForm.nutrients(fields, units: units, prefill: current) }

    private var invalid: [String] {
        FoodForm.nutrientFields.filter { !FoodForm.isValid(fields[$0.0] ?? "") }.map { $0.1 }
    }

    /// The macros' energy against the calorie target; a blank target is skipped.
    private var footer: String {
        if tried, !invalid.isEmpty { return "Type a number for \(invalid.joined(separator: ", "))." }
        guard let macros = FoodForm.macroEnergy(targets) else {
            return "Leave a target blank to skip it, or all of them for no goal. Protein, carbs and fat count \(units.energyPerGram)."
        }
        let set = FoodForm.energyMacros(targets)
        let total = "\(set.formatted(.list(type: .and)).capitalizedFirst) \(set.count == 1 ? "is" : "add up to") \(units.energyText(macros)) \(units.energyName)"
        guard let kcal = targets.energy else { return "\(total)." }
        let gap = kcal - macros
        // With a macro left blank, the rest of the calories are its, so only going over says anything.
        guard set.count == 3 || gap <= -1 else { return "\(total) of your calories." }
        let rest = abs(gap) < 1 ? "exactly your calories" : "\(units.energyText(abs(gap))) \(units.energyName) \(gap > 0 ? "under" : "over") your calories"
        return "\(total), \(rest)."
    }
}
