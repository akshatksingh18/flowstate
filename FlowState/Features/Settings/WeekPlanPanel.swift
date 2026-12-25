import SwiftUI

/// Settings' week plan: the weekdays for lifts and for runs, a run's length and place, and the
/// button that puts the next 2 weeks' runs in the Watch's Workout app.
struct WeekPlanPanel: View {
    let data: ScreenData

    @State private var sending = false
    @State private var result: String?

    var body: some View {
        let preferences = data.preferences
        let plan = WeekPlan(liftDays: preferences.liftDays, runDays: preferences.runDays,
                            runMinutes: preferences.runMinutes, runIndoor: preferences.runIndoor)
        let order = WeekPlan.ordered(Set(1...7), weekday: preferences.weekday)
        Panel("Recurring plan", trailing: plan.isEmpty ? nil : "on Today",
              footer: "Today says the day's plan; a day that passed undone moves to the next free day that week. Runs reach the Watch only when sent, at 07:00 on each run day.") {
            VStack(alignment: .leading, spacing: 12) {
                days("Lift days", plan.liftDays, order: order) { days in data.setPreferences { $0.liftDays = days.sorted() } }
                days("Run days", plan.runDays, order: order) { days in data.setPreferences { $0.runDays = days.sorted() } }
                if !plan.runDays.isEmpty || !preferences.schedule(on: Day(.now)).runDays.isEmpty {
                    Stepper(value: Binding(get: { plan.runMinutes }, set: { minutes in data.setPreferences { $0.runMinutes = minutes } }),
                            in: WeekPlan.runRange, step: 5) {
                        Text("A run: \(plan.runMinutes) min").font(Theme.font(15))
                    }
                    Toggle(isOn: Binding(get: { plan.runIndoor }, set: { on in data.setPreferences { $0.runIndoor = on } })) {
                        Text("On a treadmill").font(Theme.font(15))
                    }
                    .tint(Theme.accent)
                    HStack {
                        Button(sending ? "Sending…" : "Send runs to the Watch") { send(plan) }
                            .buttonStyle(.borderedProminent).foregroundStyle(Theme.page).tint(Theme.accent).disabled(sending)
                        Button("Remove") { remove() }.buttonStyle(.bordered).disabled(sending)
                    }
                }
                if let result {
                    Text(result).font(Theme.font(13)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func days(_ label: String, _ chosen: Set<Int>, order: [Int], set: @escaping (Set<Int>) -> Void) -> some View {
        WeekdayPicker(label: label, chosen: chosen, order: order, set: set)
    }

    private func send(_ plan: WeekPlan) {
        sending = true
        Task {
            let dates = (0..<WatchRuns.days).map { Day(.now).adding(days: $0) }.filter { day in
                data.preferences.schedule(on: day).runDays.contains(WeekPlan.weekday(day))
            }.prefix(15)
            result = await WatchRuns.send(Array(dates), minutes: plan.runMinutes, indoor: plan.runIndoor)
            sending = false
        }
    }

    private func remove() {
        sending = true
        Task {
            result = await WatchRuns.clear()
            sending = false
        }
    }
}

/// A row of weekday buttons, each on or off, in the week's order.
struct WeekdayPicker: View {
    let label: String
    let chosen: Set<Int>
    let order: [Int]
    let set: (Set<Int>) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            HStack(spacing: 6) {
                ForEach(order, id: \.self) { weekday in
                    let on = chosen.contains(weekday)
                    Button {
                        set(on ? chosen.subtracting([weekday]) : chosen.union([weekday]))
                    } label: {
                        Text(WeekPlan.shortName(weekday)).font(Theme.font(13, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(on ? Theme.accent : Theme.track, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(on ? Theme.page : Theme.text)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(label): \(WeekPlan.shortName(weekday))")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

struct ScheduleEditor: View {
    let data: ScreenData
    var focusDay: Int? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var lifts = ScreenData.Lifts.empty
    @State private var preview: WeekPlan?
    @State private var reset = false
    @State private var acknowledge = false
    @State private var opened = Day(DemoMode.now)

    var body: some View {
        let prefs = data.preferences
        let start = opened.weekStart(weekday: prefs.weekday)
        let original = prefs.schedule(on: opened)
        let plan = preview ?? original
        let order = WeekPlan.ordered(Set(1...7), weekday: prefs.weekday)
        let next = start.adding(days: 7)
        let recurring = prefs.schedule(on: next)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("This week only").font(Theme.display(28))
                    if let focusDay {
                        Text(Calendar.current.weekdaySymbols[focusDay - 1] + " · " + plan.activity(on: focusDay))
                            .font(.headline).foregroundStyle(Theme.accent)
                    }
                    Text("Try a change. Nothing is saved or sent to your Watch until you decide.")
                        .font(.subheadline).foregroundStyle(Theme.text2)
                    if let lift = LiftPlan.next(lifts.splits, finished: lifts.finished) {
                        moveMenu(lift.name, plan, start: start)
                    let session = SessionChoice(lift, preferences: prefs, day: opened, finished: lifts.finished)
                    Text("Today’s lift option · " + session.detail + (session.dumbbells ? " · Dumbbells" : ""))
                        .font(.footnote).foregroundStyle(Theme.text2)
                    }
                    WeekdayPicker(label: "Lift days", chosen: plan.liftDays, order: order) { days in
                        var edited = plan
                        edited.liftDays = days
                        update(edited)
                    }
                    WeekdayPicker(label: "Run days", chosen: plan.runDays, order: order) { days in
                        var edited = plan
                        edited.runDays = days
                        update(edited)
                    }
                    if !plan.conflicts.isEmpty {
                        Label("Two sessions on " + WeekPlan.ordered(plan.conflicts, weekday: prefs.weekday)
                            .map { WeekPlan.shortName($0) }.joined(separator: ", "), systemImage: "calendar.badge.exclamationmark")
                            .foregroundStyle(Theme.yellow)
                    }
                    if plan != original {
                        differences(original, plan, start: start)
                    }
                    if !plan.runDays.isEmpty {
                        Text("\(plan.runMinutes) min · \(plan.runIndoor ? "Treadmill" : "Outdoor run")")
                        if plan.runIndoor && preview == nil {
                            Button { if data.startTreadmill(.run) { dismiss() } } label: {
                                Self.action("Open treadmill", "figure.run.treadmill")
                            }.buttonStyle(.plain)
                        }
                    }
                    if prefs.weekOverride == start || preview != nil {
                        Button { update(recurring); reset = true } label: {
                            Self.action("Use recurring plan", "arrow.uturn.backward")
                        }.buttonStyle(.plain)
                    }
                    Panel("Next week", trailing: Format.shortDate(next)) {
                        Text(recurring.summary(weekday: prefs.weekday))
                    }
                    Text("Change recurring days in Settings → Goals and schedule. Use Send there to update Watch runs after saving.")
                        .font(.footnote).foregroundStyle(Theme.text2)
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }.padding(Theme.gutter)
            }
            .flowPage().navigationTitle("Week plan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    SheetButton("Save", disabled: plan == original && !reset) {
                        if !plan.conflicts.isEmpty { acknowledge = true } else { save(plan) }
                    }
                }
            }
            .confirmationDialog("Keep both sessions on the same day?", isPresented: $acknowledge, titleVisibility: .visible) {
                Button("Save both") { save(plan) }
                Button("Keep editing", role: .cancel) {}
            }
            .task {
                lifts = data.lifts()
                if DemoMode.page == "schedule-preview" {
                    var example = original
                    if let run = order.first(where: { original.runDays.contains($0) }) {
                        example = original.movingLift(from: order.first { original.liftDays.contains($0) }, to: run)
                    }
                    update(example)
                }
            }
        }
        // The page that opens this sheet may use plain buttons.
        .buttonStyle(.automatic).tint(Theme.accent)
    }

    private func update(_ plan: WeekPlan) {
        preview = plan
        reset = false
    }

    private func save(_ plan: WeekPlan) {
        guard opened == Day(DemoMode.now) else {
            data.report("The date changed. Reopen the week plan before saving.")
            return
        }
        if data.setPreferences({ prefs in
            if reset {
                prefs.weekOverride = nil
                prefs.weekLiftDays = nil
                prefs.weekRunDays = nil
            } else { prefs.setWeek(plan, on: opened) }
        }) { dismiss() }
    }

    /// A text button in the page's own column, a full 44 points tall.
    private static func action(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(Theme.font(15, weight: .medium)).foregroundStyle(Theme.accent)
            .frame(minHeight: 44).contentShape(Rectangle())
    }

    private func moveMenu(_ name: String, _ plan: WeekPlan, start: Day) -> some View {
        let dates = (0..<7).map { start.adding(days: $0) }.filter { $0 >= opened }
        let source = dates.first { WeekPlan.weekday($0) == focusDay && plan.liftDays.contains(WeekPlan.weekday($0)) }
            ?? dates.first { plan.liftDays.contains(WeekPlan.weekday($0)) }
        let targets = dates.filter { !plan.liftDays.contains(WeekPlan.weekday($0)) }
        return Menu {
            ForEach(targets, id: \.self) { date in
                let target = WeekPlan.weekday(date)
                Button(Format.shortDate(date) + " · " + plan.activity(on: target)) {
                    update(plan.movingLift(from: source.map { WeekPlan.weekday($0) }, to: target))
                }
            }
        } label: {
            Label((source == nil ? "Schedule " : "Move ") + name, systemImage: "arrow.left.arrow.right")
                .font(Theme.font(15, weight: .medium)).frame(minHeight: 44).contentShape(Rectangle())
        }.disabled(targets.isEmpty)
    }

    private func differences(_ before: WeekPlan, _ after: WeekPlan, start: Day) -> some View {
        Panel("Preview") {
            ForEach(0..<7, id: \.self) { index in
                let date = start.adding(days: index)
                let weekday = WeekPlan.weekday(date)
                let old = before.activity(on: weekday)
                let new = after.activity(on: weekday)
                if old != new {
                    RowView(item: RowItem(Format.shortDate(date), sub: old + " → " + new))
                }
            }
        }
    }
}

struct ScheduleButton: View {
    let data: ScreenData
    var title = "Week plan"
    var focusDay: Int? = nil
    var color: Color = Theme.accent
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            Label(title, systemImage: "calendar").font(Theme.font(14, weight: .medium))
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(color)
        .sheet(isPresented: $showing) { ScheduleEditor(data: data, focusDay: focusDay).pageInk() }
    }
}
