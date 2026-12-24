import SwiftUI

/// A meal to fill in: the foods you have at it lately, each with an amount box in its own unit.
/// Type what you had, leave the rest empty, and one button logs them all. Last time's amount sits
/// under each food to tap in, and Same as last time fills every box. Edit list adds or removes foods.
struct MealFillView: View {
    let data: ScreenData
    let slot: MealSlot
    let day: Day
    /// What was logged, for the caller's Undo.
    let onLogged: ([FoodEntry]) -> Void

    @State private var fill: MealFill
    @State private var typed: [UUID: String] = [:]
    @State private var editing = false
    @State private var picking = false
    @FocusState private var focus: UUID?

    init(data: ScreenData, slot: MealSlot, day: Day, onLogged: @escaping ([FoodEntry]) -> Void) {
        self.data = data
        self.slot = slot
        self.day = day
        self.onLogged = onLogged
        _fill = State(initialValue: MealFill(slot: slot, rows: []))
    }

    private var units: Units { data.preferences.units }

    private var amounts: [UUID: Double] {
        typed.compactMapValues { FoodForm.number($0) }
    }

    var body: some View {
        let items = fill.items(amounts)
        let total = fill.total(amounts)
        return List {
            Section {
                if fill.rows.isEmpty {
                    Text("Nothing here yet. Foods you have at \(slot.title.lowercased()) on \(MealFill.minimumDays) days show up here, or add one with Edit list.")
                        .foregroundStyle(Theme.text2)
                }
                ForEach(fill.rows) { row in fillRow(row) }
                if editing {
                    Button { picking = true } label: { Label("Add a food", systemImage: "plus") }
                }
            } footer: {
                Text(editing ? "Removed foods come back if you add them again." : "Leave a box empty to skip that food.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            Section {
                HStack(alignment: .firstTextBaseline) {
                    Text(items.isEmpty ? "Type what you had" : summary(items.count, total))
                        .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    Spacer(minLength: 8)
                    if let energy = total.energy {
                        Text("\(units.energyText(energy)) \(units.energyName)").font(Theme.number(18, weight: .semibold))
                    }
                }
                .accessibilityElement(children: .combine)
                Button { log(items.count) } label: {
                    Text(items.isEmpty ? "Log" : "Log \(items.count == 1 ? "1 food" : "\(items.count) foods")")
                        .font(Theme.font(16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Capsule().fill(Theme.accent.opacity(items.isEmpty ? 0.35 : 1)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.black)
                .disabled(items.isEmpty)
                .listRowSeparator(.hidden, edges: .bottom)
                SideBySide(spacing: 8, from: .accessibility1) {
                    if fill.canRepeat {
                        Button {
                            typed = fill.lastAmounts.mapValues { FoodForm.text($0) }
                            focus = nil
                            Haptics.tick()
                        } label: {
                            wide("Same as last time", .leading)
                        }
                    }
                    Button { editing.toggle() } label: {
                        wide(editing ? "Done editing" : "Edit list", fill.canRepeat ? .trailing : .leading)
                    }
                }
                .buttonStyle(.borderless)
                .font(Theme.font(15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .listRowSeparator(.hidden, edges: .top)
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .flowPage()
        .keepsTyping(typed)
        .navigationTitle(slot.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: data.revision) { fill = data.mealFill(slot, on: day) }
        .sheet(isPresented: $picking) {
            NavigationStack {
                MealFoodPicker(foods: data.myFoods().filter { food in !fill.rows.contains { $0.id == food.id } },
                               nothing: "Every food in My foods is on the list.") { food in
                    data.changeMealList(slot) { $0.add(food.id) }
                    picking = false
                }
            }
        }
    }

    /// A label whose whole width takes the tap, not only its words.
    private func wide(_ words: String, _ alignment: Alignment) -> some View {
        Text(words).frame(maxWidth: .infinity, minHeight: 44, alignment: alignment).contentShape(Rectangle())
    }

    private func fillRow(_ row: MealFill.Row) -> some View {
        let food = row.food
        let amount = FoodForm.number(typed[food.id] ?? "")
        let sub: String = if let amount, amount > 0, let energy = food.nutrients(amount: amount).energy {
            "\(units.energyText(energy)) \(units.energyName)"
        } else {
            row.last == nil ? "Not last time" : ""
        }
        return HStack(spacing: 10) {
            if editing {
                Button {
                    typed[food.id] = nil
                    data.changeMealList(slot) { $0.remove(food.id) }
                } label: {
                    Image(systemName: "minus.circle.fill").font(Theme.font(22)).foregroundStyle(Theme.red)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Take \(food.name) off the list")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(food.name).font(Theme.font(16)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let last = row.last, typed[food.id]?.isEmpty ?? true, !editing {
                    Button {
                        typed[food.id] = FoodForm.text(last)
                        Haptics.tick()
                    } label: {
                        Text("Last \(FoodModel.amount(last, food.unit))").font(Theme.font(13, weight: .semibold))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill(Theme.accent.opacity(0.14)))
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Last time \(FoodModel.amount(last, food.unit))")
                    .accessibilityHint("Types it in")
                } else if !sub.isEmpty {
                    Text(sub).font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("Amount", text: Binding(get: { typed[food.id] ?? "" }, set: { typed[food.id] = $0 }), prompt: Text("—"))
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: food.id)
                    .font(Theme.number(18, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 56)
                    .fixedSize()
                    .accessibilityLabel("\(food.name), \(FoodModel.unitName(food.unit))")
                Text(FoodModel.unitName(food.unit)).font(Theme.font(12)).foregroundStyle(Theme.text2)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.surfaceHigh)
                .stroke(amount != nil ? Theme.accent : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())
            .onTapGesture { focus = food.id }
        }
        .frame(minHeight: 52)
    }

    /// "4 foods · 33 g protein".
    private func summary(_ count: Int, _ total: Nutrients) -> String {
        var parts = [count == 1 ? "1 food" : "\(count) foods"]
        if let protein = total.protein { parts.append("\(Format.number(protein)) g protein") }
        return parts.joined(separator: " · ")
    }

    private func log(_ count: Int) {
        guard count > 0, let made = data.log(fill, amounts: amounts, on: day) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        typed = [:]
        onLogged(made)
    }
}

/// My foods to pick one from, searchable by name.
struct MealFoodPicker: View {
    let foods: [Food]
    /// Said when there is no food to pick.
    let nothing: String
    let pick: (Food) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let shown = foods.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        List {
            if shown.isEmpty {
                Text(foods.isEmpty ? nothing : "Nothing called “\(query)”.").foregroundStyle(Theme.text2)
            }
            ForEach(shown, id: \.id) { food in
                Button { pick(food) } label: {
                    RowView(item: RowItem(food.name, sub: food.brand.isEmpty ? nil : food.brand)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowInsets(RowView.listInsets)
            }
            .listRowBackground(Theme.surface)
        }
        .flowPage()
        .searchable(text: $query, prompt: "Search My foods")
        .navigationTitle("Add a food")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }
}
