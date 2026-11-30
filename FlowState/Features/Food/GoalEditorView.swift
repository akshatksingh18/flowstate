import SwiftUI

/// The daily goal: calories and grams, the macros' energy checked against the calories, and the
/// maintenance estimate for reference. A new goal starts today; past days keep theirs.
struct GoalEditorView: View {
    let data: ScreenData
    /// The current targets, to pre-fill.
    let current: Nutrients?
    /// Today's maintenance estimate, kcal.
    let maintenance: Double?
    let onDone: () -> Void

    @State private var fields: [Nutrient: String]
    @State private var tried = false

    init(data: ScreenData, current: Nutrients?, maintenance: Double?, onDone: @escaping () -> Void) {
        self.data = data
        self.current = current
        self.maintenance = maintenance
        self.onDone = onDone
        _fields = State(initialValue: FoodForm.fields(current ?? Nutrients()))
    }

    var body: some View {
        Form {
            Section {
                ForEach(FoodForm.nutrientFields.indices, id: \.self) { index in
                    let field = FoodForm.nutrientFields[index]
                    HStack {
                        Text(field.1)
                        TextField("—", text: Binding(get: { fields[field.0] ?? "" }, set: { fields[field.0] = $0 }))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text(field.2).foregroundStyle(Theme.text2).frame(width: 34, alignment: .leading)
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
                RowView(item: RowItem("Maintenance estimate", sub: maintenance == nil ? "Not enough data yet" : "Today, an estimate",
                                      value: maintenance.map { Format.number($0) } ?? "—", unit: "kcal"))
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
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

    private var targets: Nutrients { FoodForm.nutrients(fields) }

    private var invalid: [String] {
        FoodForm.nutrientFields.filter { !FoodForm.isValid(fields[$0.0] ?? "") }.map { $0.1 }
    }

    /// The macros' kcal against the calorie target; a blank target is skipped.
    private var footer: String {
        if tried, !invalid.isEmpty { return "\(invalid.joined(separator: ", ")): not a number." }
        guard let macros = FoodForm.macroEnergy(targets) else {
            return "Leave a target blank to skip it. Protein, carbs and fat count 4, 4 and 9 kcal per gram."
        }
        guard let kcal = targets.energy else { return "Protein, carbs and fat add up to \(Format.number(macros)) kcal." }
        let gap = kcal - macros
        let rest = abs(gap) < 1 ? "exactly your calories" : gap > 0 ? "\(Format.number(gap)) kcal under your calories" : "\(Format.number(-gap)) kcal over your calories"
        return "Protein, carbs and fat add up to \(Format.number(macros)) kcal, \(rest)."
    }
}
