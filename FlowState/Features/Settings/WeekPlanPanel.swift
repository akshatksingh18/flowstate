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
        Panel("Week plan", trailing: plan.isEmpty ? nil : "on Today",
              footer: "Today says the day's plan; a day that passed undone moves to the next free day that week. Runs reach the Watch only when sent, at 07:00 on each run day.") {
            VStack(alignment: .leading, spacing: 12) {
                days("Lift days", plan.liftDays, order: order) { days in data.setPreferences { $0.liftDays = days.sorted() } }
                days("Run days", plan.runDays, order: order) { days in data.setPreferences { $0.runDays = days.sorted() } }
                if !plan.runDays.isEmpty {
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
            let dates = plan.runDates(from: Day(.now), count: WatchRuns.days, limit: 15)
            result = await WatchRuns.send(dates, minutes: plan.runMinutes, indoor: plan.runIndoor)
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
                            .foregroundStyle(Theme.text)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(label): \(WeekPlan.shortName(weekday))")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}
