import SwiftUI

/// Today: the three scores, what they still need, the Watch's latest values, food, workouts,
/// streaks and goals, and records and milestones.
struct TodayView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var model: TodayModel?
    @State private var streaks: StreaksModel?
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if let model {
                            scores(model)
                            if !model.learning.isEmpty { learning(model) }
                            watch(model)
                            food(model.food)
                            if !model.workouts.isEmpty { workouts(model) }
                            if let streaks {
                                streakPanel(streaks)
                                if !streaks.milestones.isEmpty { milestonePanel(streaks.milestones) }
                            }
                        } else {
                            ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                        }
                        if let error = data.error {
                            Text(error).font(.caption).foregroundStyle(Theme.red)
                        }
                        if DemoMode.scrollsToEnd { Color.clear.frame(height: 1).id(Self.end) }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 24)
                }
                .flowPage()
                .navigationTitle("Today")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showsSettings = true } label: { Image(systemName: "gearshape") }
                            .accessibilityLabel("Settings")
                    }
                }
                .navigationDestination(isPresented: $showsSettings) { SettingsView(sync: sync, data: data) }
                .navigationDestination(for: ScoreSummary.Kind.self) { kind in
                    switch kind {
                    case .recovery: RecoveryView(sync: sync)
                    case .strain: StrainView(sync: sync, data: data)
                    case .sleep: SleepView(sync: sync, data: data)
                    }
                }
                .refreshable { await sync.sync(reason: "pulled to refresh") }
                .task(id: [sync.revision, data.revision]) { reload() }
                .task {
                    // Demo mode's Settings and end-of-page shots act as a tap or a scroll would, once
                    // Today has drawn; a push already set at launch left the simulator on the launch screen.
                    guard DemoMode.opensSettings || DemoMode.scrollsToEnd else { return }
                    try? await Task.sleep(for: .seconds(1))
                    if DemoMode.opensSettings {
                        showsSettings = true
                    } else {
                        // A marker after the last panel: a scroll can't pass the page's true end, so the
                        // shot shows whether the end clears the dock.
                        proxy.scrollTo(Self.end, anchor: .bottom)
                        try? await Task.sleep(for: .seconds(1))
                        proxy.scrollTo(Self.end, anchor: .bottom)
                    }
                }
            }
        }
    }

    private static let end = "today-end"

    private func reload() {
        let today = Day(.now)
        model = TodayModel.make(
            history: sync.history, profile: sync.profile, today: today,
            sleepTarget: data.preferences.sleepTarget, food: data.food(on: today, profile: sync.profile, history: sync.history)
        )
        let lifts = data.lifts()
        streaks = StreaksModel.make(
            history: sync.history, foodDays: data.foodDays(), finishedLifts: lifts.finished, splitCount: lifts.splits.count,
            today: today, weekday: data.preferences.weekday
        )
    }

    private func scores(_ model: TodayModel) -> some View {
        Panel {
            HStack(alignment: .top, spacing: 8) {
                ForEach(model.scores, id: \.kind) { score in
                    NavigationLink(value: score.kind) {
                        VStack(spacing: 6) {
                            ScoreRing(fraction: score.fraction, color: Theme.color(score.tone), size: 90, text: score.text, sub: score.unit)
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
        RowsPanel("Getting to know you", items: model.learning.map { item in
            RowItem(item.label, sub: item.sub, value: "\(item.have)/\(item.need)",
                    viz: AnyView(MeterBar(fraction: Double(item.have) / Double(max(1, item.need)), color: Theme.color(item.tone))))
        })
    }

    @ViewBuilder
    private func watch(_ model: TodayModel) -> some View {
        if model.watch.isEmpty {
            Panel("From your Watch") {
                Text("Nothing from the Watch today yet. Values appear after the next sync.")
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
        let footer = food.maintenance.map { "Maintenance estimate \(Format.number($0)) kcal, labelled as an estimate on Food." }
        return Panel("Food today", footer: footer) {
            if food.entryCount == 0 && goal == nil {
                Text("Nothing logged yet. Food you log shows here and on the Food tab.")
                    .font(.system(size: 14)).foregroundStyle(Theme.text2)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    let left = goal.map { $0 - eaten }
                    ScoreRing(fraction: goal.map { $0 > 0 ? eaten / $0 : 0 } ?? 0, color: Theme.accent, size: 66,
                              text: left.map { Format.number(max(0, $0)) } ?? Format.number(eaten))
                    VStack(alignment: .leading, spacing: 4) {
                        if let left {
                            Text(left >= 0 ? "\(Format.number(left)) kcal left" : "\(Format.number(-left)) kcal over")
                                .font(.system(size: 15, weight: .semibold))
                            Text("\(Format.number(eaten)) eaten of \(Format.number(goal ?? 0)) goal")
                                .font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                        } else {
                            Text("\(Format.number(eaten)) kcal eaten").font(.system(size: 15, weight: .semibold))
                            Text("No calorie goal set").font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                        }
                        macros(food)
                    }
                }
                if let line = FoodToday.bankLine(food) {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.text).font(.system(size: 13))
                        Spacer(minLength: 8)
                        Text(line.sub).font(.system(size: 12)).foregroundStyle(Theme.text2)
                    }
                }
                }
            }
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
        Panel("Records and milestones", footer: "Full ring: reached. Grey ring: progress towards the next one.") {
            // At most six rings, so a plain grid: a lazy one grows as its cells draw.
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
