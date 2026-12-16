import SwiftUI

/// The new-food form: name and calories required, every other value optional and blank when
/// the label doesn't give it. A barcode lookup pre-fills it, marked for checking.
struct FoodEditorView: View {
    /// How the form was reached from a barcode.
    enum Lookup: Hashable {
        /// Typed in, or the lookup wasn't allowed.
        case manual
        case found(needsCheck: Bool)
        case notFound
        case failed(String)
        /// Read from a nutrition label photo; the note says how.
        case label(String)
    }

    let data: ScreenData
    let draft: Food?
    let lookup: Lookup
    let onSaved: (Food) -> Void

    @State private var name: String
    @State private var brand: String
    @State private var unit: FoodUnit
    @State private var fields: [Nutrient: String]
    @State private var servingAmount: String
    @State private var servingLabel: String
    /// The food's own units, two rows of name and amount.
    @State private var ownNames: [String]
    @State private var ownAmounts: [String]
    @State private var category: String
    @State private var barcode: String
    @State private var favorite: Bool
    @State private var tried = false

    init(data: ScreenData, draft: Food?, lookup: Lookup, onSaved: @escaping (Food) -> Void) {
        self.data = data
        self.draft = draft
        self.lookup = lookup
        self.onSaved = onSaved
        _name = State(initialValue: draft?.name ?? "")
        _brand = State(initialValue: draft?.brand ?? "")
        _unit = State(initialValue: draft?.unit ?? .gram)
        _fields = State(initialValue: FoodForm.fields(draft?.nutrientsPerBase ?? Nutrients(), units: data.preferences.units))
        _servingAmount = State(initialValue: FoodForm.text(draft?.servingAmount))
        _servingLabel = State(initialValue: draft?.servingLabel ?? "")
        let own = draft?.ownUnits ?? []
        _ownNames = State(initialValue: (0..<FoodMeasure.limit).map { $0 < own.count ? own[$0].name : "" })
        _ownAmounts = State(initialValue: (0..<FoodMeasure.limit).map { $0 < own.count ? FoodForm.text(own[$0].amount) : "" })
        _category = State(initialValue: draft?.category ?? "")
        _barcode = State(initialValue: draft?.barcode ?? "")
        _favorite = State(initialValue: draft?.isFavorite ?? false)
    }

    var body: some View {
        Form {
            if let banner {
                Section {
                    HStack {
                        Text(banner.title).font(Theme.font(15, weight: .semibold))
                        Spacer()
                        if banner.check {
                            Text("check").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.page)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Theme.yellow))
                        }
                    }
                } footer: {
                    Text(banner.detail).foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }

            Section("Food") {
                TextField("Name (required)", text: $name)
                TextField("Brand", text: $brand)
                Toggle("Favorite", isOn: $favorite)
                Picker("Measured in", selection: $unit) {
                    Text("Grams").tag(FoodUnit.gram)
                    Text("Millilitres").tag(FoodUnit.milliliter)
                    Text("Pieces").tag(FoodUnit.piece)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(FoodForm.foodFields.indices, id: \.self) { index in
                    let field = FoodForm.foodFields[index]
                    HStack {
                        Text(field.0 == .energy ? "\(field.1) (required)" : field.1)
                        TextField("—", text: binding(field.0))
                            .accessibilityLabel(field.1)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text(FoodForm.unitName(field.0, units: units)).foregroundStyle(Theme.text2).frame(minWidth: 34, alignment: .leading)
                    }
                }
            } header: {
                Text("Per \(FoodModel.amount(unit.baseAmount, unit))")
            } footer: {
                Text("Leave a value blank when the label doesn't give it: blank stays unknown, never zero. Blank caffeine counts as none.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            Section {
                HStack {
                    Text("Amount")
                    TextField("—", text: $servingAmount)
                        .accessibilityLabel("Serving amount")
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                    Text(FoodModel.unitName(unit)).foregroundStyle(Theme.text2)
                        .frame(minWidth: 44, alignment: .leading)
                }
                TextField("Label, like \u{201C}2 biscuits\u{201D}", text: $servingLabel)
            } header: {
                Text("Serving")
            } footer: {
                Text("Optional. The serving is offered first on the amount screen.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(0..<FoodMeasure.limit, id: \.self) { index in
                    HStack {
                        TextField(index == 0 ? "Unit, like scoop" : "Another, like slice", text: $ownNames[index])
                        TextField("—", text: $ownAmounts[index])
                            .accessibilityLabel("Amount in one \(ownNames[index].isEmpty ? "unit" : ownNames[index])")
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 90)
                        Text(FoodModel.unitName(unit)).foregroundStyle(Theme.text2)
                            .frame(minWidth: 44, alignment: .leading)
                    }
                }
            } header: {
                Text("Its own units")
            } footer: {
                Text("Optional. One of each weighs or holds this much, like 1 scoop = 29 g. The amount screen can then log it in them.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            Section("More") {
                TextField("Category", text: $category)
                TextField("Barcode", text: $barcode).keyboardType(.numberPad)
            }
            .listRowBackground(Theme.surface)

            Section {
                Button(action: save) {
                    Text("Save food").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
                }
            } footer: {
                if tried, !problems.isEmpty {
                    Text(problems.joined(separator: " ")).foregroundStyle(Theme.red)
                } else if let error = data.error {
                    Text(error).foregroundStyle(Theme.red)
                }
            }
            .listRowBackground(Theme.surface)
        }
        .flowPage()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var title: String {
        switch lookup {
        case .label: "New food"
        case .manual where draft?.barcode == nil: "New food"
        default: "Barcode food"
        }
    }

    private var banner: (title: String, detail: String, check: Bool)? {
        switch lookup {
        case .manual:
            guard let code = draft?.barcode else { return nil }
            return ("Barcode \(code)", "Not looked up. Type the label in; the food is saved with its barcode for next time.", false)
        case .found(let needsCheck):
            return ("Found on Open Food Facts",
                    "From Open Food Facts, which anyone can edit: check the label before saving. Values that look wrong are left blank."
                        + (needsCheck ? " Open Food Facts marks this record as possibly wrong." : ""),
                    true)
        case .notFound:
            return ("Not on Open Food Facts", "Type the label in; the food is saved with its barcode for next time.", false)
        case .failed(let message):
            return ("Couldn't look it up", "\(message) Type the label in instead.", false)
        case .label(let note):
            return ("Read from the label", note, true)
        }
    }

    private func binding(_ nutrient: Nutrient) -> Binding<String> {
        Binding(get: { fields[nutrient] ?? "" }, set: { fields[nutrient] = $0 })
    }

    private var units: Units { data.preferences.units }

    private var trimmedBarcode: String {
        barcode.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var problems: [String] {
        let others = [("Serving amount", servingAmount)] + ownAmounts.map { ("Its own unit's amount", $0) }
        var result = FoodForm.problems(name: name, fields: fields, others: others).map { problem in
            switch problem {
            case .noName: "Give the food a name."
            case .noCalories: "Calories are required."
            case .badNumber(let label): "\(label) isn't a number."
            }
        }
        if !trimmedBarcode.isEmpty, !OpenFoodFacts.isValidBarcode(trimmedBarcode) {
            result.append("The barcode isn't a valid EAN or UPC number.")
        }
        return result
    }

    private func save() {
        tried = true
        guard problems.isEmpty else { return }
        let food = Food(
            id: draft?.id ?? UUID(), name: name, brand: brand.trimmingCharacters(in: .whitespacesAndNewlines), category: category,
            barcode: trimmedBarcode.isEmpty ? nil : trimmedBarcode, unit: unit, nutrientsPerBase: FoodForm.nutrients(fields, units: units, prefill: draft?.nutrientsPerBase),
            servingAmount: FoodForm.number(servingAmount).flatMap { $0 > 0 ? $0 : nil },
            servingLabel: servingLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            source: draft?.source ?? .label, createdAt: draft?.createdAt ?? .now, favorite: favorite ? true : nil,
            measures: OwnUnits.measures(names: ownNames, amounts: ownAmounts)
        )
        if let saved = data.save(food) { onSaved(saved) }
    }
}
