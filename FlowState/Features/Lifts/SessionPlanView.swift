import SwiftUI

struct SessionPlanView: View {
    let data: ScreenData
    let split: LiftSplit
    var compact = false
    var carried = false
    @State private var editing = false
    @State private var deadline = Date.now.addingTimeInterval(45 * 60)
    @State private var pickingTime = false
    @State private var starting = false
    @State private var previous: LiftWorkout?
    @State private var finished: [LiftWorkout] = []
    @Environment(\.openLifts) private var openLifts

    private var day: Day { Day(DemoMode.now) }
    private var choice: SessionChoice { SessionChoice(split, preferences: data.preferences, day: day, finished: finished) }

    var body: some View {
        let session = choice
        VStack(alignment: .leading, spacing: 14) {
            Panel {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(split.name).font(Theme.display(27))
                        Spacer()
                        Image(systemName: "dumbbell").foregroundStyle(Theme.accent)
                    }
                    Text(session.detail + (session.dumbbells ? " · Dumbbells" : "")).font(.subheadline).foregroundStyle(Theme.text2)
                    if carried { Text("Carried over from earlier this week").font(.subheadline).foregroundStyle(Theme.text2) }
                    if !compact { duration(session) }
                    if session.minutes != nil || session.dumbbells {
                        if !session.omitted.isEmpty {
                            Text("Left out · " + session.omitted.joined(separator: ", ")).font(.footnote)
                        }
                        HStack {
                            Text("Today only").font(.caption).foregroundStyle(Theme.text2)
                            Spacer()
                            Button("Reset for today") { save(nil, false) }.font(.subheadline).foregroundStyle(Theme.accent).buttonStyle(TapArea())
                        }
                    }
                    Button {
                        guard !starting else { return }
                        starting = true
                        Task {
                            if await data.startSession(session.split, minutes: session.minutes) { openLifts() }
                            starting = false
                        }
                    } label: {
                        Label("Start " + split.name, systemImage: "play")
                            .font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 48)
                            .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.page)
                    }
                    .buttonStyle(.plain).disabled(starting || session.preview.isEmpty)
                    SideBySide(spacing: 8, from: .xxLarge) {
                        Button {
                            deadline = Date.now.addingTimeInterval(45 * 60)
                            pickingTime = false
                            editing = true
                        } label: {
                            Label("Edit workout", systemImage: "clock")
                                .font(Theme.font(14, weight: .medium))
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain).foregroundStyle(Theme.accent)
                        SideGap()
                        ScheduleButton(data: data, title: "Move")
                    }
                }
            }
            if !compact { exercises(session) }
        }
        .task(id: "\(split.id)-\(data.revision)") {
            finished = data.lifts().finished
            previous = LiftPlan.lastDone(split, finished: finished)
            if !compact, DemoMode.page == "finish-by" {
                pickingTime = true
                editing = true
            }
        }
        .sheet(isPresented: $editing) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Time available").font(.headline)
                        duration(session)
                        DisclosureGroup("Finish by", isExpanded: $pickingTime) {
                            finishPicker(session)
                        }
                        Picker("Equipment", selection: Binding(get: { session.dumbbells }, set: { save(session.minutes, $0) })) {
                            Text("All equipment").tag(false)
                            Text("Dumbbells only").tag(true)
                        }.pickerStyle(.segmented)
                        Text(session.detail).font(Theme.display(24))
                        exercises(session)
                        Text("Changes are for today. Your saved routine stays the same.")
                            .foregroundStyle(Theme.text2)
                        if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                    }.padding(Theme.gutter)
                }
                .flowPage().navigationTitle("Edit workout")
                .toolbar { Button("Done") { editing = false } }
            }
        }
    }

    @ViewBuilder
    private func finishPicker(_ session: SessionChoice) -> some View {
        DatePicker(Calendar.current.isDateInTomorrow(deadline) ? "Tomorrow" : "End time", selection: $deadline,
                   displayedComponents: .hourAndMinute)
        TimelineView(.periodic(from: .now, by: 15)) { tick in
            let fit = LiftPlan.fit(session.split, from: tick.date, by: deadline, timing: session.timing)
            VStack(alignment: .leading, spacing: 8) {
                if let fit {
                    Button(fit.limit.map { "Use \($0) min" } ?? "Use full workout") {
                        guard LiftPlan.fit(session.split, from: .now, by: deadline, timing: session.timing) == fit else {
                            data.report("Time has moved on. Check the estimate again.")
                            return
                        }
                        save(fit.limit, session.dumbbells)
                        pickingTime = false
                    }.buttonStyle(.bordered)
                    Text(session.timing.typical == nil ? "Estimate from sets and rest if you start now." : "Estimate based on your completed sessions, including rests.")
                } else {
                    Text("No routine fits. Try a later time or change equipment.")
                }
            }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func save(_ minutes: Int?, _ dumbbells: Bool) {
        data.setPreferences {
            $0.sessionDay = day
            $0.sessionSplit = split.id
            $0.sessionMinutes = minutes
            $0.sessionDumbbells = dumbbells
        }
    }

    private func duration(_ session: SessionChoice) -> some View {
        Picker("Time available", selection: Binding(get: { session.minutes ?? 0 }, set: { save($0 == 0 ? nil : $0, session.dumbbells) })) {
            ForEach(LiftPlan.shortChoices, id: \.self) { Text("\($0) min").tag($0) }
            Text("Full").tag(0)
        }.pickerStyle(.segmented)
    }

    private func exercises(_ session: SessionChoice) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Exercises").font(.headline)
            ForEach(session.preview) { item in
                let last = previous?.exercises.first { $0.splitExerciseID == item.id && $0.name == item.name }
                let note = last.flatMap { exercise in
                    exercise.working.first.map { "Last time · " + LiftText.set($0, mode: exercise.loadMode) + " " + exercise.unit.rawValue }
                }
                // A shorter session does fewer sets; without a last time, the line under the name says how many.
                let sets = min(item.sets, session.sets ?? item.sets)
                RowView(item: note.map { RowItem(item.name, sub: $0, value: "\(sets)", unit: sets == 1 ? "set" : "sets") }
                    ?? RowItem(item.name, sub: LiftText.detail(item, sets: sets)))
                Divider()
            }
            if editing && !session.omitted.isEmpty {
                Text("Left out today · " + session.omitted.joined(separator: ", ")).font(.footnote).foregroundStyle(Theme.text2)
            }
        }
    }
}
