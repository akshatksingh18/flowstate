import SwiftUI

/// Completed workouts and the Watch readings for the selected day.
extension TodayView {
    func done(_ model: TodayModel) -> some View {
        RowsPanel(model.isToday ? "Done today" : "Done", items: model.done.map { row in
            RowItem(row.label, sub: row.sub, value: row.value, unit: row.unit)
        })
    }

    func watch(_ model: TodayModel) -> some View {
        DetailSection("Watch readings", symbol: "applewatch", expanded: DemoMode.page != "score-details") {
            RowsPanel(nil, items: model.watch.map { tile in
                RowItem(tile.label, sub: tile.sub, value: tile.value, unit: tile.unit.isEmpty ? nil : tile.unit, color: Theme.color(tile.tone),
                        viz: tile.trend.count >= 2 ? AnyView(Sparkline(values: tile.trend, color: Theme.color(tile.tone))) : nil)
            })
        }
        .id(model.day.description + "-watch")
    }
}

extension TodayView {
    @ViewBuilder
    func dailyPlan(_ model: TodayModel, _ focus: DayFocus) -> some View {
        let prefs = data.preferences
        let showRun = model.isToday && live == nil && !prefs.isResting && model.done.isEmpty
            && prefs.schedule(on: day).runDays.contains(WeekPlan.weekday(day))
        let earlySleep = prefs.openingFocus == .sleep || (prefs.openingFocus ?? .auto) == .auto && model.hour < 17
        if focus == .connect {
            Text("What would you like to do first?").font(Theme.display(32))
            Button("Log a meal") { skipSetup(); addingFood = true }
            Button("Start a workout") { skipSetup(); openLifts() }
            Button("Weigh in") { skipSetup(); weighing = true }
            focusButton(focus, model)
            Button("Continue without a Watch") { skipSetup() }
        } else {
            HStack {
                Text(model.isToday ? DayFocus.greeting(hour: model.hour) : "Day in review")
                    .font(Theme.display(32)).accessibilityAddTraits(.isHeader)
                Spacer()
                ScheduleButton(data: data)
            }
            PlanStrip(day: $chosenDay.orToday, preferences: prefs) { schedule = true }
            if earlySleep && focus != .resume { night(model) }
            if prefs.openingFocus == .food && focus != .resume { mealEvent(model) }
            if deferredFocus == day && focus != .resume {
                Button("Show next step") { deferredFocus = nil }
            } else if showRun && focus != .lift {
                PlanEvent(title: "Planned run", symbol: "figure.run") {
                    let plan = prefs.schedule(on: day)
                    Text("\(plan.runMinutes) min").font(Theme.display(26))
                    if plan.runIndoor { Button("Start treadmill") { data.startTreadmill(.run) } }
                    Button("Schedule on Watch") { schedule = true }
                }
            } else if focus == .lift, let next = model.next {
                PlanEvent(title: "Up next", symbol: "clock") { SessionPlanView(data: data, split: next.split, compact: true) }
            } else if !(prefs.openingFocus == .food && (focus == .food || focus == .meal)) {
                PlanEvent(title: model.isToday ? "Up next" : "Earlier", symbol: "clock") {
                    if focus == .meal, let usual { Text(usual.names).font(.subheadline).foregroundStyle(Theme.text2) }
                    if focus == .bedtime, let bedtime = model.bedtime { Text(bedtime.title).font(Theme.display(24)) }
                    focusButton(focus, model)
                }
            }
            if model.isToday && deferredFocus != day && focus != .resume {
                Button("Why this?") { explainingFocus = true }.font(.footnote).padding(.leading, 32)
            }
            if !earlySleep || focus == .resume { night(model) }
            if (prefs.openingFocus != .food || focus == .resume) && (focus != .food || showRun) { mealEvent(model) }
            PlanEvent(title: "Day journal", symbol: "book") { destination("Replay your day", "play", .replay) }
            if let steps = model.steps {
                NavigationLink(value: Page.steps) {
                    RowView(item: RowItem("Steps", sub: "By hour", value: Format.number(steps)))
                }.buttonStyle(.plain)
            }
            if !prefs.quiet {
                ForEach(model.scores.filter { $0.isReady && $0.kind != .sleep }, id: \.kind) { score in
                    NavigationLink(value: score.kind) {
                        RowView(item: RowItem(score.kind.rawValue, sub: score.sub, value: score.text))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func skipSetup() { data.setPreferences { $0.skippedSetup = true } }

    @ViewBuilder
    private func night(_ model: TodayModel) -> some View {
        if let asleep = model.asleep {
            PlanEvent(title: model.isToday ? "Last night" : "Sleep", symbol: "moon") {
                SleepGlance(asleep: asleep, timeline: SleepTimeline.make(ScoreHistory(sync.history)[day]?.sleep),
                            comparison: model.sleepComparison)
            }
        }
    }

    private func mealEvent(_ model: TodayModel) -> some View {
        PlanEvent(title: "Meals", symbol: "fork.knife") {
            Button { addingFood = true } label: {
                RowView(item: RowItem("Log food", sub: data.preferences.quiet ? nil : model.foodHeadline?.text, value: "+"))
            }.buttonStyle(.plain)
            if model.isToday {
                TonightView(data: data, sync: sync, day: model.day) { logged($0, slot: .dinner) }
            }
        }
    }
}
