import SwiftUI

struct BudgetPreview: View {
    let data: ScreenData
    let diary: FoodDiary
    let bank: CalorieBank
    @Environment(\.dismiss) private var dismiss
    @State private var all: Bool?

    private var units: Units { data.preferences.units }
    private var whole: Bool { all ?? (diary.allToday || diary.spread == .whole) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    let model = FoodModel.make(diary, today: diary.day, units: units)
                    let goal = bank.today?.goal ?? 0
                    let canChange = model.bank?.choice != nil
                    let allowance = canChange ? bank.allocation(on: diary.day, goal: goal, allToday: whole) : bank.todayAllowance
                    if canChange {
                        Picker("Use savings", selection: Binding(get: { whole }, set: { all = $0 })) {
                            Text("Spread evenly").tag(false)
                            Text("All today").tag(true)
                        }.pickerStyle(.segmented)
                    }
                    Panel("Today", trailing: units.energyName) {
                        RowView(item: RowItem("Base goal", value: units.energyText(goal)))
                        RowView(item: RowItem("Bank adjustment", value: units.signedEnergy(allowance - goal)))
                        RowView(item: RowItem("Logged", value: units.energyText(model.eaten)))
                        if model.incompleteEnergy { Text("Some foods are missing energy values.") }
                        else {
                            Text(units.energyText(abs(allowance - model.eaten)) + (allowance >= model.eaten ? " left" : " over"))
                                .font(Theme.display(36))
                        }
                    }
                    if bank.banked >= 0 {
                        Panel("Daily allowance", footer: "Assumes you use each allowance in full. Your base goals stay unchanged.") {
                            ForEach(0..<7, id: \.self) { index in
                                let day = bank.weekStart.adding(days: index)
                                if day >= diary.day, let target = data.goal(on: day)?.energy {
                                    let amount = bank.allocation(on: day, goal: target, allToday: whole)
                                    RowView(item: RowItem(Format.shortDate(day), value: units.energyText(amount), unit: units.energyName))
                                }
                            }
                        }
                    }
                    if canChange {
                        Button("Apply for today") {
                            guard diary.day == Day(.now) else { dismiss(); return }
                            if data.setPreferences({ $0.bankAllOn = whole ? diary.day : nil }) { dismiss() }
                        }.buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                    }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }.padding(Theme.gutter)
            }.flowPage().navigationTitle("Food budget")
                .toolbar { Button("Close") { dismiss() } }
        }
    }
}

struct DinnerIdeas: View {
    let data: ScreenData
    let day: Day
    let recipes: [Recipe]
    let model: FoodModel
    let units: Units
    let quiet: Bool
    let open: (Recipe) -> Void
    let logged: ([FoodEntry]) -> Void
    var expanded = false
    @State private var chosen: RepeatRequest?

    private var matches: [Recipe] {
        recipes.filter { recipe in
            guard !quiet, !model.incompleteEnergy, let room = model.remaining else { return true }
            guard let energy = recipe.portion.energy else { return false }
            return energy <= room
        }
    }

    var body: some View {
        DetailSection(quiet || model.incompleteEnergy || model.remaining == nil ? "Saved recipes" : "What fits tonight?",
                      symbol: "fork.knife", expanded: expanded) {
            Panel {
                if !quiet, let dinner = model.dinner {
                    Text("\(Format.number(dinner.protein)) g protein left").font(.subheadline).foregroundStyle(Theme.text2)
                }
                if matches.isEmpty && (model.dinner == nil || quiet) {
                    Text("No matching full servings. Open My foods to adjust a portion.")
                }
                ForEach(matches, id: \.id) { recipe in
                    Button { open(recipe) } label: {
                        RowView(item: RowItem(recipe.name, sub: "1 serving · Adjust portion",
                                              value: quiet ? nil : recipe.portion.energy.map { units.energyText($0) },
                                              unit: quiet ? nil : units.energyName))
                    }.buttonStyle(.plain)
                }
                if !quiet, let dinner = model.dinner {
                    ForEach(dinner.options.indices, id: \.self) { index in
                        let option = dinner.options[index]
                        Button {
                            if let meal = option.meal, let entries = data.previewMeal(meal, slot: .dinner, on: day) {
                                chosen = RepeatRequest(entries: entries, day: day, slot: .dinner)
                            }
                        } label: {
                            RowView(item: RowItem(option.label, sub: option.sub, value: option.value, unit: units.energyName))
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .sheet(item: $chosen) { request in RepeatSheet(data: data, request: request, done: logged) }
    }
}

/// Load the full diary only after the person asks to browse dinner ideas.
struct TonightView: View {
    let data: ScreenData
    let sync: HealthSync
    let day: Day
    let logged: ([FoodEntry]) -> Void
    @State private var browsing = false
    @State private var recipes: [Recipe] = []
    @State private var model: FoodModel?
    @State private var selected: Recipe?

    var body: some View {
        let quiet = data.preferences.quiet
        if browsing {
            if let model {
                DinnerIdeas(data: data, day: day, recipes: recipes, model: model, units: data.preferences.units, quiet: quiet,
                            open: { selected = $0 }, logged: { entries in
                    browsing = false
                    logged(entries)
                }, expanded: true)
                .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                    if let selected { RecipeSheet(data: data, recipe: selected, day: day, left: data.left(on: day)) }
                }
                .onChange(of: data.revision) { load() }
            }
        } else {
            Button(quiet ? "Browse saved recipes" : "What fits tonight?") {
                load()
                browsing = true
            }.buttonStyle(TapArea())
        }
    }

    private func load() {
        let diary = data.diary(on: day, profile: sync.profile, history: sync.history)
        model = FoodModel.make(diary, today: day, units: data.preferences.units)
        recipes = data.recipes()
    }
}
