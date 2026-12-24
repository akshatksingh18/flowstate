import SwiftUI

/// The body goal: cut, maintain or bulk, a goal weight, a rate per week and an end date, with where
/// the rate ends up. It starts today; earlier days keep their phase. It never changes the food goal.
struct BodyGoalView: View {
    let data: ScreenData
    let records: ScreenData.BodyRecords
    let onDone: () -> Void

    @State private var phase: GoalPhase.Phase
    @State private var rate: String
    @State private var goal: String
    @State private var hasEnd: Bool
    @State private var end: Date
    @State private var removing = false
    /// The goal in force, which can be removed.
    private let current: GoalPhase?
    private let today = Day(.now)
    private let unit: MassUnit

    init(data: ScreenData, records: ScreenData.BodyRecords, onDone: @escaping () -> Void) {
        self.data = data
        self.records = records
        self.onDone = onDone
        let unit = BodyProgress.displayUnit(records.readings, preferred: data.preferences.massUnit)
        self.unit = unit
        let current = BodyProgress.phase(on: Day(.now), in: records.phases)
        self.current = current
        _phase = State(initialValue: current?.phase ?? .cut)
        _rate = State(initialValue: current?.ratePerWeek.map { FoodForm.text(unit.value(fromKilograms: abs($0))) } ?? "")
        _goal = State(initialValue: current?.targetKilograms.map { FoodForm.text((unit.value(fromKilograms: $0) * 10).rounded() / 10) } ?? "")
        _hasEnd = State(initialValue: current?.endDay.map { $0 > Day(.now) } ?? false)
        let fallback = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: .now) ?? .now
        _end = State(initialValue: current?.endDay.map { $0.start() }.flatMap { $0 > .now ? $0 : nil } ?? fallback)
    }

    var body: some View {
        Form {
            Section("Phase") {
                Picker("Phase", selection: $phase) {
                    ForEach(GoalPhase.Phase.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if phase != .maintain {
                Section {
                    HStack {
                        Text("Goal weight")
                        TextField("Optional", text: $goal)
                            .accessibilityLabel("Goal weight, \(unit.rawValue)")
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text(unit.rawValue).foregroundStyle(Theme.text2)
                    }
                    HStack {
                        Text("Rate")
                        TextField("—", text: $rate)
                            .accessibilityLabel("Rate, \(unit.rawValue) per week")
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                        Text("\(unit.rawValue) per week").foregroundStyle(Theme.text2)
                    }
                    Toggle("End date", isOn: $hasEnd)
                    if hasEnd {
                        DatePicker("Until", selection: $end, in: (Day(.now).adding(days: 1).start())..., displayedComponents: .date)
                    }
                    if let near = endsNear {
                        LabeledContent("Ends near", value: "\(BodyModel.weight(near, unit)) \(unit.rawValue)")
                    }
                } header: {
                    Text("Target")
                } footer: {
                    Text(problem ?? "The weekly change chart marks weeks on target. Starts today; earlier days keep their phase.")
                        .foregroundStyle(problem == nil ? Theme.text2 : Theme.red)
                }
                .listRowBackground(Theme.surface)
            } else {
                Section {
                    LabeledContent("Starts", value: "Today")
                } footer: {
                    Text("Weeks within \(Format.number(unit.value(fromKilograms: BodyProgress.maintainTolerance), digits: 2)) \(unit.rawValue) count as on target. Earlier days keep their phase.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }

            Section {
                RowView(item: RowItem("Daily food goal", sub: "Set on the Food page", value: records.foodGoal.map { data.preferences.units.energyText($0) } ?? "—",
                                      unit: data.preferences.units.energyName))
                RowView(item: .caloriesBurned(learned: records.learned?.daily, estimate: records.maintenance, units: data.preferences.units))
            } header: {
                Text("Calories")
            } footer: {
                Text("The phase never changes the food goal by itself.").foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)

            if let current { removal(current) }

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .keepsTyping([phase.rawValue, rate, goal, hasEnd ? "\(Day(end))" : ""])
        .navigationTitle("Body goal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onDone) }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    guard problem == nil else { return }
                    let kilograms = magnitude.map { unit.kilograms($0) }
                    if data.setPhase(phase, from: today, goal: goalKilograms, rate: kilograms, endDay: hasEnd ? Day(end) : nil) { onDone() }
                }
            }
        }
    }

    private func removal(_ current: GoalPhase) -> some View {
        Section {
            Button("Remove body goal", role: .destructive) { removing = true }
                .foregroundStyle(Theme.red)
                .confirmationDialog("Remove this body goal?", isPresented: $removing, titleVisibility: .visible) {
                    Button("Remove", role: .destructive) {
                        if data.deletePhase(current.id) { onDone() } else { Haptics.refused() }
                    }
                } message: {
                    Text(records.phases.contains { $0.startDay < current.startDay }
                        ? "The goal before it counts again. Your weigh-ins stay." : "Your weigh-ins stay.")
                }
        }
        .listRowBackground(Theme.surface)
    }

    /// The typed rate, unsigned, in `unit`.
    private var magnitude: Double? { FoodForm.number(rate).flatMap { $0 > 0 ? $0 : nil } }

    /// The typed goal weight, in kg.
    private var goalKilograms: Double? { FoodForm.number(goal).flatMap { $0 > 0 ? unit.kilograms($0) : nil } }

    private var problem: String? {
        guard phase != .maintain else { return nil }
        if !FoodForm.isValid(goal) { return "Type a number for the goal weight." }
        if let goalKilograms, let now = BodyProgress.sevenDayMean(records.readings, endingOn: today)?.kilograms,
           phase == .cut ? goalKilograms >= now : goalKilograms <= now {
            return "Type a goal weight \(phase == .cut ? "below" : "above") your weight now."
        }
        if !FoodForm.isValid(rate) { return "Type a number for the rate." }
        if let magnitude, unit.kilograms(magnitude) > GoalPhase.maximumRate {
            return "Rates up to \(BodyModel.weight(GoalPhase.maximumRate, unit)) \(unit.rawValue) per week are accepted."
        }
        return nil
    }

    /// Today's 7-day mean moved by the rate to the end date.
    private var endsNear: Double? {
        guard hasEnd, let magnitude, let signed = GoalPhase.rate(unit.kilograms(magnitude), for: phase),
              let start = BodyProgress.sevenDayMean(records.readings, endingOn: today)?.kilograms
        else { return nil }
        return BodyProgress.endsNear(start, ratePerWeek: signed, from: today, to: Day(end))
    }
}
