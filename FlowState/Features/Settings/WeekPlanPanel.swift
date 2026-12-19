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
                            .buttonStyle(.borderedProminent).tint(Theme.accent).disabled(sending)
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
    @Environment(\.dismiss) private var dismiss
    @State private var lifts = ScreenData.Lifts.empty

    var body: some View {
        let day = Day(DemoMode.now)
        let prefs = data.preferences
        let start = day.weekStart(weekday: prefs.weekday)
        let plan = prefs.schedule(on: day)
        let order = WeekPlan.ordered(Set(1...7), weekday: prefs.weekday)
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Panel("This week", trailing: Format.shortDate(start), footer: "Tap a day to add or remove it. These changes expire at the end of this week. Send Watch runs again after edits.") {
                        VStack(alignment: .leading, spacing: 16) {
                            if let next = LiftPlan.next(lifts.splits, finished: lifts.finished) {
                                Menu("Move " + next.name) {
                                    ForEach(0..<7, id: \.self) { index in
                                        let date = start.adding(days: index)
                                        let destination = WeekPlan.weekday(date)
                                        if date > day && !plan.liftDays.contains(destination) {
                                            Button(Format.weekday(date, wide: true) + ", " + Format.shortDate(date)) {
                                                var changed = plan
                                                let source = (0..<7).map { start.adding(days: $0) }.first {
                                                    $0 >= day && plan.liftDays.contains(WeekPlan.weekday($0))
                                                }
                                                if let source { changed.liftDays.remove(WeekPlan.weekday(source)) }
                                                changed.liftDays.insert(destination)
                                                data.setPreferences { $0.setWeek(changed, on: day) }
                                            }
                                        }
                                    }
                                    Button("Cancel", role: .cancel) {}
                                }
                            }
                            WeekdayPicker(label: "Lift days", chosen: plan.liftDays, order: order) { days in
                                var edited = plan
                                edited.liftDays = days
                                data.setPreferences { $0.setWeek(edited, on: day) }
                            }
                            WeekdayPicker(label: "Run days", chosen: plan.runDays, order: order) { days in
                                var edited = plan
                                edited.runDays = days
                                data.setPreferences { $0.setWeek(edited, on: day) }
                            }
                            if prefs.weekOverride == start {
                                Button("Reset to recurring plan") { data.setPreferences { $0.weekOverride = nil } }
                            }
                            if !plan.runDays.isEmpty {
                                Text("\(plan.runMinutes) min · \(plan.runIndoor ? "Treadmill" : "Outdoor run")")
                                if plan.runIndoor {
                                    Button("Open treadmill") { if data.startTreadmill(.run) { dismiss() } }
                                }
                            }
                        }
                    }
                    WeekPlanPanel(data: data)
                    let next = start.adding(days: 7)
                    Panel("Next week", trailing: Format.shortDate(next)) {
                        Text(prefs.schedule(on: next).summary(weekday: prefs.weekday))
                    }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }.padding(Theme.gutter)
            }
            .flowPage()
            .task(id: data.revision) { lifts = data.lifts() }
            .navigationTitle("Week plan")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct ScheduleButton: View {
    let data: ScreenData
    var title = "Week plan"
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            Label(title, systemImage: "calendar").font(Theme.font(14, weight: .medium))
        }
        .buttonStyle(.plain).foregroundStyle(Theme.accent)
        .sheet(isPresented: $showing) { ScheduleEditor(data: data) }
    }
}
