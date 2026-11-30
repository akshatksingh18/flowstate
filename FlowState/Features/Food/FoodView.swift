import Charts
import SwiftUI

/// The Food tab: one day's diary against the goal, the ways to add food, the week's calorie
/// bank and the maintenance estimate. Tapping a logged line edits it; long-pressing a meal saves,
/// edits or deletes it.
struct FoodView: View {
    private struct Reload: Equatable {
        let day: Day
        let revision: Int
        let writes: Int
    }

    private struct EntrySheet: Identifiable {
        let id = UUID()
        let title: String
        let entries: [FoodEntry]
    }

    let sync: HealthSync
    let data: ScreenData

    @State private var day = Day(.now)
    @State private var model: FoodModel?
    @State private var diary: FoodDiary?
    @State private var adding: FoodAddView.Start?
    @State private var editingGoal = false
    @State private var editing: EntrySheet?
    @State private var savingMeal: FoodModel.Meal?
    @State private var mealName = ""
    @State private var deletingMeal: FoodModel.Meal?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    stepper
                    if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .dockPage()
            .navigationTitle("Food")
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Goal") { editingGoal = true } }
            }
            .task(id: Reload(day: day, revision: sync.revision, writes: data.revision)) {
                let loaded = data.diary(on: day, profile: sync.profile, history: sync.history)
                diary = loaded
                model = FoodModel.make(loaded, today: Day(.now), units: units)
            }
            .sheet(item: $adding) { start in FoodAddView(data: data, day: day, start: start, left: left) }
            .sheet(isPresented: $editingGoal) {
                NavigationStack {
                    GoalEditorView(data: data, current: diary?.goal, maintenance: diary?.maintenance?.value?.total) { editingGoal = false }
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

    private var units: Units { data.preferences.units }

    /// The day's kcal and protein left against its goal.
    private var left: (kcal: Double?, protein: Double?) {
        FoodForm.left(goal: diary?.goal, eaten: NutrientTotals((diary?.entries ?? []).map(\.nutrients)).total)
    }

    private var stepper: some View {
        let today = Day(.now)
        return HStack {
            Button { day = day.adding(days: -1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 36) }
                .accessibilityLabel("Previous day")
            Spacer()
            Text(model?.title ?? FoodModel.title(day, today: today, calendar: .current))
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            Button { day = day.adding(days: 1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 36) }
                .disabled(day >= today)
                .accessibilityLabel("Next day")
        }
        .foregroundStyle(Theme.text)
        .background(Capsule().fill(Theme.surfaceHigh))
    }

    @ViewBuilder
    private func content(_ model: FoodModel) -> some View {
        Panel(footer: model.summary) { top(model) }

        addButtons

        ForEach(model.meals.indices, id: \.self) { index in
            mealPanel(model.meals[index])
        }

        if let bank = model.bank { self.bank(bank) }

        if let dinner = model.dinner {
            Panel("Protein left for dinner", footer: "Saved meals that close the protein gap and stay within the goal.") {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Format.number(dinner.protein)).font(Theme.number(26, weight: .bold))
                    Text("g protein · \(units.energyText(dinner.kcal)) \(units.energyName) left").font(.system(size: 13)).foregroundStyle(Theme.text2)
                }
                .padding(.bottom, 8)
                ForEach(dinner.options.indices, id: \.self) { index in
                    let option = dinner.options[index]
                    Rectangle().fill(Theme.line).frame(height: 1)
                    RowView(item: RowItem(option.label, sub: option.sub, value: option.value, unit: units.energyName))
                }
            }
        }

        if !model.maintenance.isEmpty {
            RowsPanel("Maintenance estimate", trailing: units.energyName, footer: model.maintenanceNote, items: model.maintenance.map {
                RowItem($0.label, sub: $0.sub, value: $0.value, emphasised: $0.emphasised)
            })
        } else if let note = model.maintenanceNote {
            Text(note).font(.caption).foregroundStyle(Theme.text2).padding(.horizontal, 16)
        }
    }

    private var addButtons: some View {
        HStack(spacing: 8) {
            addButton("Scan barcode", "barcode.viewfinder", .scan)
            addButton("Search", "magnifyingglass", .search)
            addButton("My foods", "fork.knife", .myFoods)
            addButton("Saved meals", "bookmark", .meals)
        }
    }

    private func addButton(_ title: String, _ symbol: String, _ start: FoodAddView.Start) -> some View {
        Button { adding = start } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 18)).frame(height: 22)
                Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(PanelSurface())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }

    /// One meal: each line opens its entries; long-press for save, edit and delete.
    private func mealPanel(_ meal: FoodModel.Meal) -> some View {
        Panel(meal.title, trailing: meal.kcal > 0 ? "\(units.energyText(meal.kcal)) \(units.energyName)" : nil, flush: true) {
            if meal.lines.isEmpty { RowView(item: RowItem("Nothing logged")) }
            ForEach(meal.lines.indices, id: \.self) { index in
                let line = meal.lines[index]
                Button { editing = EntrySheet(title: line.label, entries: meal.lineEntries[index]) } label: {
                    RowView(item: RowItem(line.label, sub: line.sub, value: line.kcal.map { units.energyText($0) } ?? "—",
                                          unit: units.energyName))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < meal.lines.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .contextMenu {
            if !meal.lines.isEmpty {
                Button {
                    mealName = meal.title
                    savingMeal = meal
                } label: { Label("Save \(meal.title) as a meal", systemImage: "bookmark") }
                Button { editing = EntrySheet(title: meal.title, entries: meal.entries) } label: {
                    Label("Edit amounts", systemImage: "slider.horizontal.3")
                }
                Button(role: .destructive) { deletingMeal = meal } label: { Label("Delete \(meal.title)", systemImage: "trash") }
            }
        }
    }

    private func top(_ model: FoodModel) -> some View {
        let left = model.goal.map { $0 - model.eaten }
        return HStack(spacing: 16) {
            ScoreRing(fraction: model.goal.map { $0 > 0 ? model.eaten / $0 : 0 } ?? 0, color: Theme.accent, size: 104,
                      text: units.energyText(left.map { abs($0) } ?? model.eaten),
                      sub: "\(units.energyName) \(left.map { $0 >= 0 ? "left" : "over" } ?? "eaten")")
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                ForEach(model.macros.indices, id: \.self) { index in
                    let macro = model.macros[index]
                    GridRow {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(macro.name).font(.system(size: 13))
                            Text("\(Format.number(macro.eaten))\(macro.goal.map { " / \(Format.number($0))" } ?? "") g")
                                .font(Theme.number(11.5, weight: .regular)).foregroundStyle(Theme.text2)
                        }
                        MeterBar(fraction: macro.goal.map { $0 > 0 ? macro.eaten / $0 : 0 } ?? 0, color: Theme.accent, width: 96, height: 6)
                    }
                }
            }
        }
    }

    private func bank(_ bank: FoodModel.Bank) -> some View {
        Panel("This week's calories", trailing: bank.range, footer: bank.footnote) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(units.energyText(bank.weekLeft)).font(Theme.number(26, weight: .bold))
                    Text("\(units.energyName) left this week").font(.system(size: 13)).foregroundStyle(Theme.text2)
                }
                Spacer()
                Text("\(units.signedEnergy(bank.banked)) banked").font(.caption).foregroundStyle(Theme.text2)
            }
            weekChart(bank).padding(.vertical, 10)
            ForEach(bank.rows.indices, id: \.self) { index in
                let row = bank.rows[index]
                Rectangle().fill(Theme.line).frame(height: 1)
                RowView(item: RowItem(row.label, sub: row.sub, value: row.value, emphasised: row.emphasised))
            }
        }
    }

    /// Each day's food against the goal line; today's bar shows the room left to its allowance.
    private func weekChart(_ bank: FoodModel.Bank) -> some View {
        Chart {
            ForEach(bank.bars.indices, id: \.self) { index in
                let bar = bank.bars[index]
                let eaten = bar.eaten ?? 0
                if bar.isToday && bank.allowance > eaten {
                    BarMark(x: .value("Day", bar.label), yStart: .value("kcal", eaten), yEnd: .value("kcal", bank.allowance), width: .ratio(0.64))
                        .cornerRadius(3)
                        .foregroundStyle(Theme.accent.opacity(0.18))
                }
                BarMark(x: .value("Day", bar.label), yStart: .value("kcal", 0), yEnd: .value("kcal", eaten), width: .ratio(0.64))
                    .cornerRadius(3)
                    .foregroundStyle((eaten > bank.goal ? Theme.yellow : Theme.accent).opacity(bar.isToday ? 0.55 : 1))
            }
            RuleMark(y: .value("Goal", bank.goal))
                .foregroundStyle(Theme.text2)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("goal \(units.energyText(bank.goal))").font(.system(size: 10)).foregroundStyle(Theme.text2)
                }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.system(size: 10)).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 120)
        .accessibilityLabel("Calories each day this week against the goal")
    }
}
