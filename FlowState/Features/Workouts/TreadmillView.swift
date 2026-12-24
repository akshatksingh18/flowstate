import SwiftUI

/// A treadmill or stair climber session while it runs: the mode, the clock and calories, what the
/// machine shows (each change starts a new part), the rails switch, Finish and Discard.
struct TreadmillView: View {
    let data: ScreenData
    let session: TreadmillSession
    let onFinish: (TreadmillSession) -> Void

    @State private var kilograms: Double?
    @State private var discarding = false

    var body: some View {
        let units = data.preferences.units
        TimelineView(.periodic(from: session.startedAt, by: 1)) { timeline in
            let model = TreadmillModel.make(session, kilograms: kilograms, now: timeline.date, units: units)
            List {
                Group {
                    Section {
                        Picker("Machine", selection: Binding(get: { model.mode }, set: { mode in change(mode) })) {
                            Text("Walk").tag(TreadmillSession.Mode.walk)
                            Text("Run").tag(TreadmillSession.Mode.run)
                            Text("Stair climber").tag(TreadmillSession.Mode.stairs)
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                    Section {
                        VStack(spacing: 6) {
                            Text(model.clock).font(Theme.number(48, weight: .bold))
                            if let kcal = model.kcal {
                                Text("\(kcal) \(units.energyName) so far").font(Theme.font(16, weight: .semibold))
                            } else {
                                Text(TreadmillModel.needsWeight).font(Theme.font(15)).foregroundStyle(Theme.text2)
                            }
                            if let rate = model.rate { Text(rate).font(Theme.font(13.5)).foregroundStyle(Theme.text2) }
                            Text(model.span).font(Theme.font(13)).foregroundStyle(Theme.text2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                    }
                    Section {
                        if model.mode == .stairs {
                            stepper("Steps a minute", value: model.steps ?? "0", unit: "steps/min",
                                    down: { nudge { $0.stepsPerMinute = clamp(($0.stepsPerMinute ?? 60) - 5, Treadmill.stepsRange) } },
                                    up: { nudge { $0.stepsPerMinute = clamp(($0.stepsPerMinute ?? 60) + 5, Treadmill.stepsRange) } })
                        } else {
                            stepper("Speed", value: model.speed ?? "0", unit: model.speedUnit,
                                    down: { nudge { $0.speed = TreadmillModel.stepped(speed: $0.speed ?? 0, by: -1, units: units) } },
                                    up: { nudge { $0.speed = TreadmillModel.stepped(speed: $0.speed ?? 0, by: 1, units: units) } })
                            stepper("Incline", value: model.grade ?? "0", unit: "%",
                                    down: { nudge { $0.grade = clamp(($0.grade ?? 0) - 1, Treadmill.gradeRange) } },
                                    up: { nudge { $0.grade = clamp(($0.grade ?? 0) + 1, Treadmill.gradeRange) } })
                        }
                        if let rails = model.rails {
                            Toggle(isOn: Binding(get: { rails }, set: { on in nudge { $0.rails = on } })) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Held the rails")
                                    if let sub = model.railsSub { Text(sub).font(Theme.font(12.5)).foregroundStyle(Theme.text2) }
                                }
                            }
                            .tint(Theme.accent)
                        }
                    } footer: {
                        Text("Set what the machine shows; each change starts a new part. If the Watch records a workout too, FlowState's number is used for these minutes.")
                            .foregroundStyle(Theme.text2)
                    }
                    Section("Parts") {
                        ForEach(model.parts.indices, id: \.self) { index in
                            let part = model.parts[index]
                            RowView(item: RowItem(part.time, sub: part.setting, value: part.value))
                        }
                    }
                    Section {
                        Button { finish() } label: {
                            Text("Finish").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Color.black)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                    Section {
                        Button("Discard session", role: .destructive) { discarding = true }
                            .foregroundStyle(Theme.red)
                            .frame(maxWidth: .infinity)
                            .confirmationDialog("Discard this session?", isPresented: $discarding, titleVisibility: .visible) {
                                Button("Discard session", role: .destructive) { data.deleteTreadmill(session.id) }
                            } message: {
                                Text("Nothing from it is kept.")
                            }
                    }
                    if let error = data.error {
                        Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .listStyle(.insetGrouped)
            .listGutter()
        }
        .task { kilograms = data.kilograms(on: Day(session.startedAt)) }
    }

    private func stepper(_ name: String, value: String, unit: String, down: @escaping () -> Void, up: @escaping () -> Void) -> some View {
        let controls = HStack(spacing: 12) {
            StepButton(symbol: "minus", name: "Less \(name.lowercased())", step: down)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(Theme.number(22))
                Text(unit).font(Theme.font(12)).foregroundStyle(Theme.text2)
            }
            .fixedSize()
            .frame(minWidth: 84)
            .accessibilityElement(children: .combine)
            StepButton(symbol: "plus", name: "More \(name.lowercased())", step: up)
        }
        // With large text the name goes above the buttons rather than squeezing the number.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(name).font(Theme.font(15))
                Spacer(minLength: 8)
                controls
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(name).font(Theme.font(15))
                controls
            }
        }
        .padding(.vertical, 2)
    }

    private func clamp(_ value: Double, _ range: ClosedRange<Double>) -> Double {
        min(range.upperBound, max(range.lowerBound, value))
    }

    private func nudge(_ change: (inout TreadmillSession.Segment) -> Void) {
        data.changeTreadmill(session, change)
        Haptics.tick()
    }

    private func change(_ mode: TreadmillSession.Mode) {
        nudge { segment in
            segment.mode = mode
            if mode == .stairs {
                segment.stepsPerMinute = segment.stepsPerMinute ?? 60
            } else {
                segment.speed = segment.speed ?? Treadmill.defaultSpeed(mode)
                segment.grade = segment.grade ?? 0
                if mode == .run, (segment.speed ?? 0) < (Treadmill.defaultSpeed(.run) ?? 0) - 1 {
                    segment.speed = Treadmill.defaultSpeed(.run)
                }
            }
        }
    }

    private func finish() {
        if let finished = data.finishTreadmill(session) { onFinish(finished) }
    }
}

/// A finished treadmill session: its calories, distance, each part and any Watch workout over it.
struct TreadmillSummaryView: View {
    let data: ScreenData
    let session: TreadmillSession
    let workouts: [WorkoutRecord]

    @Environment(\.dismiss) private var dismiss
    @State private var kilograms: Double?
    @State private var deleting = false

    var body: some View {
        let units = data.preferences.units
        let model = TreadmillModel.make(session, kilograms: kilograms, units: units)
        NavigationStack {
            List {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.title).font(Theme.font(22, weight: .bold))
                            Text([model.span, model.clock, model.distance].compactMap { $0 }.joined(separator: " · "))
                                .font(Theme.font(14)).foregroundStyle(Theme.text2)
                            if let kcal = model.kcal {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(kcal).font(Theme.number(34, weight: .bold))
                                    Text(units.energyName).font(Theme.font(15)).foregroundStyle(Theme.text2)
                                }
                                .padding(.top, 4)
                            } else {
                                Text(TreadmillModel.needsWeight).font(Theme.font(14)).foregroundStyle(Theme.text2)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Section("Parts") {
                        ForEach(model.parts.indices, id: \.self) { index in
                            let part = model.parts[index]
                            RowView(item: RowItem(part.time, sub: part.setting, value: part.value))
                        }
                    }
                    if let watch = overlapping {
                        Section {
                            RowView(item: RowItem("The Watch's \(Format.activity(watch.activity))",
                                                  sub: watch.activeEnergy.map { "Apple counted \(units.energyText($0)) active \(units.energyName); FlowState's number is used for these minutes" }
                                                    ?? "FlowState's number is used for these minutes"))
                        }
                    }
                    Section {
                        Button("Delete session", role: .destructive) { deleting = true }.foregroundStyle(Theme.red)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .listStyle(.insetGrouped)
            .flowPage()
            .navigationTitle("Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Delete this session?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete session", role: .destructive) {
                    data.deleteTreadmill(session.id)
                    dismiss()
                }
            } message: {
                Text("It leaves the treadmill log and the day's calories.")
            }
            .task { kilograms = data.kilograms(on: Day(session.startedAt)) }
        }
    }

    /// The Watch workout over most of the session, if one was recorded.
    private var overlapping: WorkoutRecord? {
        guard let end = session.endedAt else { return nil }
        return workouts.first { workout in
            let overlap = min(end, workout.end).timeIntervalSince(max(session.startedAt, workout.start))
            return overlap > 0 && overlap >= min(end.timeIntervalSince(session.startedAt), workout.end.timeIntervalSince(workout.start)) / 2
        }
    }
}
