import SwiftUI

/// Completed workouts and the Watch readings for the selected day.
extension TodayView {
    @ViewBuilder
    func gentleDay(_ model: TodayModel) -> some View {
        Text(model.isToday ? DayFocus.greeting(hour: model.hour) : "Day in review")
            .font(Theme.display(30)).accessibilityAddTraits(.isHeader)
        if model.isToday, live != nil { focusButton(.resume, model) }
        if let asleep = model.asleep {
            Label("Sleep · " + Format.hoursMinutes(asleep), systemImage: "moon")
        }
        NotePanel(data: data, day: model.day, category: .memory)
        NotesLink(data: data)
        GentleToggle(data: data)
    }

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
        let plan = prefs.schedule(on: day)
        let runFirst = model.isToday && live == nil && !prefs.isResting && model.done.isEmpty
            && prefs.openingFocus != .food && focus != .bedtime && model.plan?.band != .red
            && WeekPlan.runFirst(due: model.runDue, carried: model.carriedRun,
                                 liftDue: !plan.liftDays.isEmpty && model.liftDue && model.next != nil)
        if model.isToday, focus != .resume, focus != .connect, prefs.isResting {
            Text("Rest day").font(Theme.display(30))
            night(model)
            if model.bedtime != nil { focusButton(.bedtime, model) }
            else { focusButton(.journal, model) }
            Button("Optional walk", systemImage: "figure.walk") { _ = data.startTreadmill(.walk) }
        } else if focus == .connect {
            FirstTaskPicker(data: data, meal: { addingFood = true }, train: { openLifts() },
                            weight: { weighing = true }) { focusButton(.connect, model) }
        } else if model.isToday, live == nil, let single = prefs.singleTask(on: day) {
            singleDay(single)
        } else {
            HStack {
                Text(model.isToday ? DayFocus.greeting(hour: model.hour) : "Day in review")
                    .font(Theme.display(30)).accessibilityAddTraits(.isHeader)
                Spacer()
                ScheduleButton(data: data)
            }
            if model.isToday, prefs.style(on: day) == .travel {
                Label(TimeZone.current.localizedName(for: .generic, locale: .current) ?? TimeZone.current.identifier, systemImage: "clock")
                    .font(.caption).foregroundStyle(Theme.text2)
            }
            let earlySleep = prefs.openingFocus == .sleep && focus != .resume
            if earlySleep { night(model) }
            if deferredFocus == day && focus != .resume {
                EmptyView()
            } else if runFirst {
                RunPlanCard(data: data, plan: plan, carried: model.carriedRun) { schedule = true }
            } else if focus == .lift, let next = model.next {
                SessionPlanView(data: data, split: next.split, compact: true, carried: model.carriedLift)
            } else {
                Poster(family: focus.family, symbol: focus.posterSymbol) {
                VStack(alignment: .leading, spacing: 14) {
                    if focus == .food, !prefs.quiet, let line = model.foodHeadline { Text(line.text).font(Theme.display(24)) }
                    if focus == .meal, let usual { Text(usual.names).font(.subheadline) }
                    if focus == .bedtime, let bedtime = model.bedtime { Text(bedtime.title).font(Theme.display(24)) }
                    if focus == .workouts {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.done.count == 1 ? "Workout complete" : "\(model.done.count) workouts complete").font(Theme.display(24))
                            Text(model.done.map(\.name).joined(separator: " · ")).font(.subheadline).foregroundStyle(Theme.text2)
                        }
                    }
                    focusButton(focus, model)
                }
                }
            }
            if !prefs.quiet {
                let ready = model.scores.filter(\.isReady)
                if !ready.isEmpty { ScoreTiles(scores: ready) }
            }
            if model.isToday && focus != .resume {
                HStack {
                    if deferredFocus == day {
                        Button("Show next step") { deferredFocus = nil }
                    } else {
                        WhyThisButton(later: { deferredFocus = day }, preferences: { path.append(Page.settings) })
                    }
                    Spacer()
                    OneTaskButton(data: data, day: day, title: back == nil ? "One task today" : "Ease back in", symbol: "leaf")
                }.font(.subheadline).buttonStyle(TapArea())
            }
            if prefs.openingFocus == .food && focus != .resume && focus != .food { mealEvent(model) }
            if !earlySleep { night(model) }
            if prefs.openingFocus != .food || focus == .resume {
                if focus != .food || runFirst { mealEvent(model) }
            }
            if !model.done.isEmpty && !prefs.quiet {
                DetailSection("Completed (\(model.done.count))", symbol: "checkmark.circle") { done(model) }
            }
            destination("Replay your day", "play", .replay)
            DetailSection("At a glance", symbol: "chart.xyaxis.line", expanded: DemoMode.page == "glance") {
                if let steps = model.steps {
                    NavigationLink(value: Page.steps) {
                        RowView(item: RowItem("Steps", sub: "By hour", value: Format.number(steps)))
                    }.buttonStyle(.plain)
                }
                destination("View health details", "heart", .health)
            }
        }
    }

    @ViewBuilder
    private func night(_ model: TodayModel) -> some View {
        if let asleep = model.asleep {
            PlanEvent(title: model.isToday ? "Last night" : "Sleep", symbol: "moon", color: Theme.sleep) {
                SleepGlance(asleep: asleep, timeline: SleepTimeline.make(ScoreHistory(sync.history)[day]?.sleep),
                            comparison: model.sleepComparison)
            }
        }
    }

    private func mealEvent(_ model: TodayModel) -> some View {
        PlanEvent(title: "Meals", symbol: "fork.knife", color: Theme.food) {
            Button { addingFood = true } label: {
                RowView(item: RowItem("Log food", sub: data.preferences.quiet ? nil : model.foodHeadline?.text, value: "+"))
            }.buttonStyle(.plain)
            if model.isToday {
                TonightView(data: data, sync: sync, day: model.day) { logged($0, slot: $0.first?.slot ?? .dinner) }
            }
        }
    }
}
