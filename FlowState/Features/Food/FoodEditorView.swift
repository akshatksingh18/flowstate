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
    let editing: Bool
    /// Set when an edited food can be deleted here.
    var onDeleted: (() -> Void)?
    let onSaved: (Food) -> Void

    @State private var name: String
    @State private var brand: String
    @State private var unit: FoodUnit
    @State private var basis: FoodForm.LabelBasis
    @State private var labelPrefill: Nutrients
    @State private var basisNotice: String?
    @State private var fields: [Nutrient: String]
    @State private var servingAmount: String
    @State private var servingLabel: String
    @State private var countedName = ""
    @State private var countedAmount = ""
    /// The food's own units, two rows of name and amount.
    @State private var ownNames: [String]
    @State private var ownAmounts: [String]
    @State private var category: String
    @State private var barcode: String
    @State private var favorite: Bool
    @State private var tried = false

    init(data: ScreenData, draft: Food?, lookup: Lookup, editing: Bool = false, onDeleted: (() -> Void)? = nil,
         onSaved: @escaping (Food) -> Void) {
        self.data = data
        self.draft = draft
        self.lookup = lookup
        self.editing = editing
        self.onDeleted = onDeleted
        self.onSaved = onSaved
        let unit = draft?.unit ?? .gram
        let serving = (draft?.servingAmount).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let initialBasis: FoodForm.LabelBasis = serving != nil || draft?.nutrientsPerBase == nil ||
            draft?.nutrientsPerBase == Nutrients.unknown ? .serving : .standard
        let initialAmount = initialBasis.amount(unit: unit, serving: serving) ?? unit.baseAmount
        let label = FoodForm.labelValues(draft?.nutrientsPerBase ?? .unknown, unit: unit, amount: initialAmount)
        _name = State(initialValue: draft?.name ?? "")
        _brand = State(initialValue: draft?.brand ?? "")
        _unit = State(initialValue: unit)
        _basis = State(initialValue: initialBasis)
        _labelPrefill = State(initialValue: label)
        _fields = State(initialValue: FoodForm.fields(label, units: data.preferences.units))
        _servingAmount = State(initialValue: serving.map { AmountField.typed($0) } ?? "")
        _servingLabel = State(initialValue: draft?.servingLabel ?? "")
        let own = draft?.ownUnits ?? []
        _ownNames = State(initialValue: (0..<FoodMeasure.limit).map { $0 < own.count ? own[$0].name : "" })
        _ownAmounts = State(initialValue: (0..<FoodMeasure.limit).map { $0 < own.count ? AmountField.typed(own[$0].amount) : "" })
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
                .disabled(editing)
            }
            .listRowBackground(Theme.surface)

            Section {
                HStack {
                    Text("Serving size")
                    TextField("Amount", text: $servingAmount)
                        .accessibilityLabel("Serving size")
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                    Text(FoodModel.unitName(unit)).foregroundStyle(Theme.text2)
                }
                TextField("Serving name, e.g. 1 scoop", text: $servingLabel)
                if unit == .gram || unit == .milliliter {
                    DisclosureGroup("Counted serving") {
                        TextField("Unit name, e.g. biscuit", text: $countedName)
                        HStack {
                            Text("Units in one serving")
                            TextField("Count", text: $countedAmount)
                                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        }
                        if let countedMeasure {
                            Text("1 \(countedMeasure.name) = \(FoodModel.amount(countedMeasure.amount, unit))")
                                .font(.subheadline).foregroundStyle(Theme.text2)
                        }
                    }
                }
                Picker("Nutrition on label", selection: Binding(get: { basis }, set: switchBasis)) {
                    Text("Per serving").tag(FoodForm.LabelBasis.serving)
                    Text("Per " + FoodModel.amount(unit.baseAmount, unit)).tag(FoodForm.LabelBasis.standard)
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Serving and nutrition label")
            } footer: {
                Text(basisNotice ?? "Enter the serving printed on the package and its nutrition below. If the label gives values per \(FoodModel.amount(unit.baseAmount, unit)), choose that option.")
                    .foregroundStyle(basisNotice == nil ? Theme.text2 : Theme.red)
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(FoodForm.foodFields.indices, id: \.self) { index in
                    let field = FoodForm.foodFields[index]
                    HStack {
                        Text(field.0 == .energy ? "\(field.1) (required)" : field.1).lineLimit(1).fixedSize()
                        TextField("—", text: binding(field.0))
                            .accessibilityLabel(field.1)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text(FoodForm.unitName(field.0, units: units)).foregroundStyle(Theme.text2).frame(minWidth: 34, alignment: .leading)
                    }
                }
            } header: {
                Text(basis == .serving ? labelAmount.map { "Per serving · " + FoodModel.amount($0, unit) } ?? "Per serving"
                     : "Per " + FoodModel.amount(unit.baseAmount, unit))
            } footer: {
                Text("Leave a value blank when the label doesn't give it: blank stays unknown, never zero. Blank caffeine counts as none.").foregroundStyle(Theme.text2)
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
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                }
            } header: {
                Text("Its own units")
            } footer: {
                Text("Optional. Enter how much one scoop, slice or other unit weighs or holds. You can log in either unit.").foregroundStyle(Theme.text2)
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

            if editing, let draft, let onDeleted {
                DeleteFoodSection(data: data, food: draft, kind: "food", onDeleted: onDeleted)
            }
        }
        .flowPage()
        .keepsTyping(filledIn)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: servingAmount) { basisNotice = nil }
    }

    /// Everything the form would lose, as text.
    private var filledIn: [String] {
        var parts: [String] = [name, brand, servingAmount, servingLabel, countedName, countedAmount, category, barcode]
        parts.append(unit.rawValue)
        parts.append(favorite ? "favorite" : "")
        parts += ownNames + ownAmounts
        parts += FoodForm.foodFields.map { fields[$0.0] ?? "" }
        return parts
    }

    private var title: String {
        if editing { return "Edit food" }
        return switch lookup {
        case .label: "New food"
        case .manual where draft?.barcode == nil: "New food"
        default: "Barcode food"
        }
    }

    private var banner: (title: String, detail: String, check: Bool)? {
        if editing { return nil }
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

    private var serving: Double? {
        if let original = draft?.servingAmount, original.isFinite, original > 0,
           servingAmount == AmountField.typed(original) { return original }
        return FoodForm.number(servingAmount).flatMap { $0 > 0 ? $0 : nil }
    }

    private var labelAmount: Double? { basis.amount(unit: unit, serving: serving) }

    private var labelValues: Nutrients { FoodForm.nutrients(fields, units: units, prefill: labelPrefill) }

    private var countedMeasure: FoodMeasure? {
        OwnUnits.countedServing(name: countedName, count: FoodForm.number(countedAmount), serving: serving)
    }

    private var measures: [FoodMeasure] {
        var values = OwnUnits.measures(names: ownNames, amounts: ownAmounts, previous: draft?.ownUnits ?? []) ?? []
        if let countedMeasure, unit == .gram || unit == .milliliter {
            values.removeAll { $0.name.caseInsensitiveCompare(countedMeasure.name) == .orderedSame }
            values.insert(countedMeasure, at: 0)
        }
        return values
    }

    private func switchBasis(_ next: FoodForm.LabelBasis) {
        guard next != basis else { return }
        if next == .serving, serving == nil { servingAmount = AmountField.typed(unit.baseAmount) }
        let hasValues = fields.values.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if hasValues {
            guard fields.values.allSatisfy({ FoodForm.isValid($0) }),
                  let current = FoodForm.storedValues(labelValues, unit: unit, amount: labelAmount),
                  let target = next.amount(unit: unit, serving: serving) else {
                basisNotice = "Enter a valid serving size and nutrition before switching the label basis."
                return
            }
            let converted = FoodForm.labelValues(current, unit: unit, amount: target)
            labelPrefill = converted
            fields = FoodForm.fields(converted, units: units)
        }
        basis = next
        basisNotice = nil
    }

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
        if basis == .serving && serving == nil {
            result.append("Enter the positive amount in one serving.")
        } else if !servingAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && serving == nil {
            result.append("Serving size must be greater than zero.")
        }
        if !trimmedBarcode.isEmpty, !OpenFoodFacts.isValidBarcode(trimmedBarcode) {
            result.append("The barcode isn't a valid EAN or UPC number.")
        }
        if OwnUnits.hasHalfRow(names: ownNames, amounts: ownAmounts) {
            result.append("Give each of its own units a name and an amount, or clear both.")
        }
        if unit == .gram || unit == .milliliter {
            if (!countedName.isEmpty || !countedAmount.isEmpty), countedMeasure == nil {
                result.append("Enter the unit name, count and serving size, or clear the counted serving.")
            }
            if measures.count > FoodMeasure.limit {
                result.append("Keep at most \(FoodMeasure.limit) named units.")
            }
        }
        if result.isEmpty, FoodForm.storedValues(labelValues, unit: unit, amount: labelAmount) == nil {
            result.append("Check that the nutrition and serving size are within a usable range.")
        }
        return result
    }

    private func save() {
        tried = true
        guard problems.isEmpty, let stored = FoodForm.storedValues(labelValues, unit: unit, amount: labelAmount) else { return }
        let food = Food(
            id: draft?.id ?? UUID(), name: name, brand: brand.trimmingCharacters(in: .whitespacesAndNewlines), category: category,
            barcode: trimmedBarcode.isEmpty ? nil : trimmedBarcode, unit: unit, nutrientsPerBase: stored,
            servingAmount: serving,
            servingLabel: servingLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            source: draft?.source ?? .label, createdAt: draft?.createdAt ?? .now, favorite: favorite ? true : nil,
            measures: measures.isEmpty ? nil : measures
        )
        if let saved = data.save(food) { onSaved(saved) }
    }
}
