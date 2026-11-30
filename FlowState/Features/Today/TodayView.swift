import SwiftUI

/// Today: the three scores, what they still need, the Watch's latest values, food, workouts,
/// streaks and goals, the calorie line, and records and milestones.
struct TodayView: View {
    private enum Page: Hashable { case settings }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @State private var model: TodayModel?
    @State private var streaks: StreaksModel?
    @State private var addingFood = false
    @State private var connecting = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let model {
                        if HealthProbe.shared.isUnasked || DemoMode.isEmpty { connectHealth }
                        scores(model)
                        if !model.learning.isEmpty { learning(model) }
                        watch(model)
                        food(model.food)
                        if !model.workouts.isEmpty { workouts(model) }
                        if let streaks { streakPanel(streaks) }
                        if let line = FuelLine.make(model.food, units: units) {
                            Panel("Eaten and burned", trailing: line.unit, footer: line.note) { FuelLineView(line: line) }
                        }
                        if let streaks, !streaks.milestones.isEmpty { milestonePanel(streaks.milestones) }
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                    }
                    if let error = data.error {
                        Text(error).font(.caption).foregroundStyle(Theme.red)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .dockPage()
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(Page.settings) } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: Page.self) { _ in SettingsView(sync: sync, data: data) }
            .navigationDestination(for: ScoreSummary.Kind.self) { kind in
                switch kind {
                case .recovery: RecoveryView(sync: sync)
                case .strain: StrainView(sync: sync, data: data)
                case .sleep: SleepView(sync: sync, data: data)
                }
            }
            .sheet(isPresented: $addingFood) {
                FoodAddView(data: data, day: Day(.now), start: .search,
                            left: FoodForm.left(goal: model?.food.goal, eaten: model?.food.eaten ?? Nutrients()))
            }
            .demoPage("settings") { SettingsView(sync: sync, data: data) }
            .demoPage("recovery") { RecoveryView(sync: sync) }
            .demoPage("strain") { StrainView(sync: sync, data: data) }
            .demoPage("sleep") { SleepView(sync: sync, data: data) }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .task(id: [sync.revision, data.revision]) { reload() }
        }
    }

    private var units: Units { data.preferences.units }

    private func reload() {
        let today = Day(.now)
        model = TodayModel.make(
            history: sync.history, profile: sync.profile, today: today,
            sleepTarget: data.preferences.sleepTarget, food: data.food(on: today, profile: sync.profile, history: sync.history),
            units: units
        )
        let lifts = data.lifts()
        streaks = StreaksModel.make(
            history: sync.history, foodDays: data.foodDays(), finishedLifts: lifts.finished, splitCount: lifts.splits.count,
            today: today, weekday: data.preferences.weekday, units: units
        )
    }

    /// Offered until Health has been asked once; iOS then shows its own sheet.
    private var connectHealth: some View {
        Panel("Start here", footer: "Next, Apple asks what FlowState may read and save. Your health data stays on this phone.") {
            Text("FlowState gets your heart rate, sleep and workouts from Apple Health.")
                .font(.system(size: 15))
                .fixedSize(horizontal: false, vertical: true)
            Button {
                connecting = true
                Task {
                    if let message = await HealthProbe.shared.requestAccess() { data.report(message) }
                    connecting = false
                }
            } label: {
                Label("Connect Apple Health", systemImage: "heart").font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .disabled(connecting)
            .padding(.top, 14)
        }
    }

    private func scores(_ model: TodayModel) -> some View {
        Panel(footer: "How ready your body is, how hard it has worked and how well you slept. Tap one to see why.") {
            HStack(alignment: .top, spacing: 8) {
                ForEach(model.scores, id: \.kind) { score in
                    NavigationLink(value: score.kind) {
                        VStack(spacing: 6) {
                            ScoreRing(fraction: score.fraction, color: Theme.color(score.tone), size: 90, text: score.text, sub: score.unit,
                                      name: score.kind.rawValue)
                            Text(score.kind.rawValue).font(.system(size: 14, weight: .semibold))
                            Text(score.sub).font(.system(size: 11.5)).foregroundStyle(Theme.text2)
                                .multilineTextAlignment(.center).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens \(score.kind.rawValue)")
                }
            }
        }
    }

    private func learning(_ model: TodayModel) -> some View {
        RowsPanel("Getting to know you",
                  footer: "Your scores compare you with your own normal, so they need some days of data first.", items: model.learning.map { item in
            RowItem(item.label, sub: item.sub, value: "\(item.have)/\(item.need)",
                    viz: AnyView(MeterBar(fraction: Double(item.have) / Double(max(1, item.need)), color: Theme.color(item.tone))))
        })
    }

    @ViewBuilder
    private func watch(_ model: TodayModel) -> some View {
        if model.watch.isEmpty {
            Panel("From your Watch") {
                Text("Nothing from your Watch today yet. Wear it and your readings show up here.")
                    .font(.system(size: 14)).foregroundStyle(Theme.text2)
            }
        } else {
            RowsPanel("From your Watch", items: model.watch.map { tile in
                RowItem(tile.label, sub: tile.sub, value: tile.value, unit: tile.unit.isEmpty ? nil : tile.unit,
                        viz: tile.trend.count >= 2 ? AnyView(Sparkline(values: tile.trend, color: Theme.color(tile.tone))) : nil)
            })
        }
    }

    private func food(_ food: FoodToday) -> some View {
        let goal = food.goal?.energy
        let eaten = food.eaten.energy ?? 0
        let footer = food.maintenance.map { "You've burned about \(units.energyText($0)) \(units.energyName) today (estimate)." }
        return Panel("Food today", footer: footer) {
            if food.entryCount == 0 && goal == nil {
                Text("Nothing logged yet today. Log what you eat and your calories and protein add up here.")
                    .font(.system(size: 14)).foregroundStyle(Theme.text2)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    let left = goal.map { $0 - eaten }
                    ScoreRing(fraction: goal.map { $0 > 0 ? eaten / $0 : 0 } ?? 0, color: Theme.accent, size: 66,
                              text: units.energyText(left.map { max(0, $0) } ?? eaten))
                    VStack(alignment: .leading, spacing: 4) {
                        if let left {
                            Text("\(units.energyText(abs(left))) \(units.energyName) \(left >= 0 ? "left" : "over")")
                                .font(.system(size: 15, weight: .semibold))
                            Text("\(units.energyText(eaten)) eaten of \(units.energyText(goal ?? 0)) goal")
                                .font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                        } else {
                            Text("\(units.energyText(eaten)) \(units.energyName) eaten").font(.system(size: 15, weight: .semibold))
                            Text("Set a daily goal on the Food tab").font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                        }
                        macros(food)
                    }
                }
                if let line = FoodToday.bankLine(food, units: units) {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.text).font(.system(size: 13))
                        Spacer(minLength: 8)
                        Text(line.sub).font(.system(size: 12)).foregroundStyle(Theme.text2)
                    }
                }
                }
            }
            Button { addingFood = true } label: {
                Label("Log food", systemImage: "plus").font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .padding(.top, 14)
        }
    }

    private func macros(_ food: FoodToday) -> some View {
        let rows: [(String, Double?, Double?)] = [
            ("Protein", food.eaten.protein, food.goal?.protein),
            ("Carbs", food.eaten.carbs, food.goal?.carbs),
            ("Fat", food.eaten.fat, food.goal?.fat),
        ]
        return Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
            ForEach(rows.indices, id: \.self) { index in
                let (name, eaten, goal) = rows[index]
                GridRow {
                    Text(name).font(.system(size: 12.5))
                    MeterBar(fraction: goal.map { $0 > 0 ? (eaten ?? 0) / $0 : 0 } ?? 0, color: Theme.accent, width: 100, height: 5)
                    Text("\(Format.number(eaten ?? 0))\(goal.map { "/\(Format.number($0))" } ?? "") g")
                        .font(Theme.number(12, weight: .regular)).foregroundStyle(Theme.text2)
                }
            }
        }
        .padding(.top, 4)
    }

    private func streakPanel(_ streaks: StreaksModel) -> some View {
        RowsPanel("Streaks and goals", items: streaks.streaks.map { streak in
            RowItem(streak.label, sub: streak.sub, value: streak.value,
                    viz: AnyView(MeterBar(fraction: streak.fraction, color: Theme.accent)))
        })
    }

    private func milestonePanel(_ milestones: [StreaksModel.Milestone]) -> some View {
        Panel("Records and milestones", footer: "A green ring is reached; a grey one shows how close you are.") {
            // At most six rings, so a plain grid.
            Grid(horizontalSpacing: 8, verticalSpacing: 14) {
                ForEach(Array(stride(from: 0, to: milestones.count, by: 3)), id: \.self) { start in
                    GridRow(alignment: .top) {
                        ForEach(start..<min(start + 3, milestones.count), id: \.self) { index in
                            milestoneCell(milestones[index])
                        }
                    }
                }
            }
        }
    }

    private func milestoneCell(_ milestone: StreaksModel.Milestone) -> some View {
        VStack(spacing: 5) {
            ScoreRing(fraction: milestone.fraction, color: milestone.reached ? Theme.accent : Theme.text2, size: 58,
                      text: milestone.value)
            Text(milestone.label).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Text(milestone.sub).font(.system(size: 11)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func workouts(_ model: TodayModel) -> some View {
        RowsPanel("Workouts today", trailing: "strain", items: model.workouts.map { line in
            RowItem(line.label, sub: line.sub, value: line.strain.map { Format.number($0, digits: 1) } ?? "—",
                    viz: AnyView(MeterBar(fraction: (line.strain ?? 0) / 21, color: Theme.strain, width: 50)))
        })
    }
}
