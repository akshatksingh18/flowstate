import SwiftUI

/// A lift session's exercise sections: the header with its swap, menu and note; the set columns;
/// logged sets, the next set as a block or a row, and the sets still to come.
extension LiftSessionView {
    func exerciseSection(_ exercise: LiftExercise, lasts: [UUID: LiftExercise], isCurrent: Bool) -> some View {
        let last = lasts[exercise.id]
        let planned = self.planned(exercise, last: last)
        let suggestion = self.suggestion(exercise, last: last)
        return Section {
            if !exercise.sets.isEmpty {
                let expanded = expandedSets.contains(exercise.id)
                Button {
                    if expanded { expandedSets.remove(exercise.id) } else { expandedSets.insert(exercise.id) }
                } label: {
                    HStack {
                        Label("\(exercise.sets.count) logged · Review", systemImage: "checkmark.circle")
                        Spacer()
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    }.font(.subheadline).frame(minHeight: 40).contentShape(Rectangle())
                }
                .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                .buttonStyle(.borderless).listRowBackground(Theme.surface)
            }
            if (expandedSets.contains(exercise.id) && !exercise.sets.isEmpty) || (!isCurrent && exercise.working.count < planned) {
                columns(exercise).listRowBackground(Theme.surface)
            }
            if expandedSets.contains(exercise.id) {
                ForEach(exercise.sets) { set in
                    doneRow(set, exercise: exercise, last: last)
                        .listRowBackground(Theme.surface)
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                data.changeLift(workout, "Deleting the set") { try $0.removeSet(set.id, from: exercise.id) }
                            }
                            .tint(.red)
                        }
                }
            }
            if exercise.working.count < planned || dropping == exercise.id {
                if isCurrent {
                    if workout.isLater(exercise) {
                        returnRow(exercise, remaining: planned - exercise.working.count, last: last)
                    }
                    if isStalled(exercise) { stallRow(exercise, last: last) }
                    nextBlock(exercise, last: last, suggestion: suggestion)
                } else {
                    nextRow(exercise, last: last, suggestion: suggestion)
                }
            }
            if let problem, problem.exerciseID == exercise.id {
                Text(problem.text).font(.caption).foregroundStyle(Theme.red).listRowBackground(Theme.surface)
            }
            if (!isCurrent || expandedSets.contains(exercise.id)) && exercise.working.count + 1 < planned {
                ForEach(exercise.working.count + 1 ..< planned, id: \.self) { index in
                    laterRow(index: index, last: last, exercise: exercise)
                        .listRowBackground(Theme.surface)
                }
            }
            Button {
                if workout.stoppedIDs?.contains(exercise.id) == true {
                    data.changeLift(workout, "Resuming") { _ = $0.stoppedIDs?.remove(exercise.id) }
                    return
                }
                extraSets[exercise.id, default: 0] += 1
            } label: {
                Label(workout.stoppedIDs?.contains(exercise.id) == true ? "Resume" : "Add set", systemImage: "plus").font(Theme.font(14))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .listRowBackground(Theme.surface)
        } header: {
            header(exercise, lasts: lasts)
        } footer: {
            Text(footer(exercise, last: last, isCurrent: isCurrent)).foregroundStyle(Theme.text2)
        }
    }

    /// The name with its load type, swap and menu; then what it stands in for today, and its note.
    func header(_ exercise: LiftExercise, lasts: [UUID: LiftExercise]) -> some View {
        let note = lifts.note(exercise.name)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(exercise.name).font(Theme.font(17, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Text(LiftText.mode(exercise.loadMode).lowercased()).font(.caption)
                if exercise.sets.isEmpty {
                    Button { swapping = exercise } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Swap \(exercise.name) for today")
                }
                Menu {
                    if workout.isLater(exercise) {
                        Button("Bring forward", systemImage: "arrow.up") { moveLater(exercise, false) }
                    } else if canWait(exercise, lasts: lasts) {
                        Button(exercise.pair == nil ? "Do later" : "Do superset later", systemImage: "arrow.down") {
                            moveLater(exercise, true)
                        }
                    }
                    Button { history = exercise } label: { Label("History", systemImage: "clock.arrow.circlepath") }
                    Button { noting = exercise } label: {
                        Label(note == nil ? "Add a note" : "Change the note", systemImage: "square.and.pencil")
                    }
                    Button { setPerSide(exercise.perSide != true, exercise) } label: {
                        Label(exercise.perSide == true ? "Log both sides as one" : "Log left and right", systemImage: "arrow.left.and.right")
                    }
                    if exercise.pair != nil {
                        Button { data.changeLift(workout, "Ending the superset") { try $0.unpair(exercise.id) } } label: {
                            Label("End the superset", systemImage: "xmark.circle")
                        }
                    } else if let next = workout.exercises.drop(while: { $0.id != exercise.id }).dropFirst().first,
                              !workout.isLater(exercise), !workout.isLater(next) {
                        Button { data.changeLift(workout, "Making a superset") { try $0.pairWithNext(exercise.id) } } label: {
                            Label("Superset with \(next.name)", systemImage: "link")
                        }
                    }
                    Button("Remove from this session", role: .destructive) {
                        if exercise.sets.isEmpty { remove(exercise) } else { removing = exercise }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .accessibilityLabel("\(exercise.name) options")
                }
            }
            if let planned = exercise.insteadOf {
                Text("Today only, in place of \(planned)").font(.caption).foregroundStyle(Theme.text2)
            }
            if let partner = Superset.partner(of: exercise, in: workout.exercises) {
                Label("Superset with \(partner.name)", systemImage: "link").font(.caption).foregroundStyle(Theme.sleep)
            }
            if let note {
                Button { noting = exercise } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "square.and.pencil").font(.caption).foregroundStyle(Theme.text2)
                        Text(note).font(Theme.font(14)).foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Your note: \(note)")
                .accessibilityHint("Changes the note")
            }
        }
        .textCase(nil)
    }

    func footer(_ exercise: LiftExercise, last: LiftExercise?, isCurrent: Bool) -> String {
        var parts = ["Rest \(LiftText.rest(LiftPlan.rest(exercise, in: split))) after each set."]
        if let partner = Superset.partner(of: exercise, in: workout.exercises) {
            let rest = max(LiftPlan.rest(exercise, in: split), LiftPlan.rest(partner, in: split))
            parts = ["No rest before \(partner.name); rest \(LiftText.rest(rest)) after both."]
        }
        if let range = LiftPlan.repRange(exercise, in: split) {
            let aim = range.aim(today: exercise.working, last: last?.working ?? [], planned: planned(exercise, last: last), unit: exercise.unit,
                                mode: exercise.loadMode, gear: gear)
            parts = [LiftText.aim(range, aim, unit: exercise.unit, mode: exercise.loadMode)]
            if exercise.working.isEmpty, !isWarmingUp(exercise) {
                let offered = LiftPlan.suggestion(exercise, last: last, range: range, planned: planned(exercise, last: last), gear: gear)
                if let words = LiftText.oneMore(last: last?.working.first, offered: offered?.reps, mode: exercise.loadMode) { parts.append(words) }
            }
        } else if let last, let beat = LiftProgress.nextToBeat(exercise, last) {
            parts.append("Set \(exercise.working.count + 1) last time: \(LiftText.set(beat, mode: exercise.loadMode)).")
        }
        if let set = exercise.working.last, let left = set.repsLeft {
            parts.append("Set \(exercise.working.count): \(LiftText.left(left)).")
        }
        if isWarmingUp(exercise), (last?.warmUps ?? []).isEmpty, exercise.warmUps.count < LiftPlan.warmUpShares.count,
           exercise.loadMode != .addedWeight, exercise.loadMode != .timed {
            parts.append(LiftText.warmUpRamp)
        }
        // The open exercise has a row for it.
        if !isCurrent, exercise.sets.isEmpty,
           let stall = LiftText.stall(LiftProgress.trend(LiftProgress.history(of: exercise, in: lifts.finished, excluding: workout.id))) {
            parts.append(stall)
        }
        if exercise.sets.isEmpty, !exercise.equipmentNote.isEmpty { parts.insert(exercise.equipmentNote + ".", at: 0) }
        return parts.joined(separator: " ")
    }

    /// Column widths, growing at half the text's pace so last time keeps its room.
    private var column: (number: CGFloat, load: CGFloat, reps: CGFloat) {
        let scale = (1 + textScale) / 2
        return (number: 30 * scale, load: 68 * scale, reps: 48 * scale)
    }

    /// The reps column, or both sides' while they are logged on their own.
    private func repsWidth(_ exercise: LiftExercise) -> CGFloat {
        exercise.perSide == true ? column.reps * 2 + 8 : column.reps
    }

    private func columns(_ exercise: LiftExercise) -> some View {
        HStack(spacing: 8) {
            Text("Set").frame(width: column.number, alignment: .leading)
            Text("Last time").frame(maxWidth: .infinity, alignment: .leading)
            Text(exercise.unit.rawValue).frame(width: column.load, alignment: .leading)
            if exercise.perSide == true {
                Text("Left").frame(width: column.reps, alignment: .leading)
                Text("Right").frame(width: column.reps, alignment: .leading)
            } else {
                Text(exercise.loadMode == .timed ? "Sec" : "Reps").frame(width: column.reps, alignment: .leading)
            }
            Text("").frame(width: 44)
        }
        .font(.caption)
        .foregroundStyle(Theme.text2)
        .accessibilityHidden(true)
    }

    private func lastText(_ last: LiftExercise?, index: Int, mode: LoadMode) -> String {
        guard let sets = last?.working, sets.indices.contains(index) else { return "—" }
        return LiftText.set(sets[index], mode: mode)
    }

    private func doneRow(_ set: LiftSet, exercise: LiftExercise, last: LiftExercise?) -> some View {
        let number = LiftText.number(set, in: exercise)
        let before = LiftPlan.lastTime(set, of: exercise, last: last).map { LiftText.set($0, mode: exercise.loadMode) } ?? "—"
        let name = set.isWarmUp ? "Warm-up" : "Set \(number)"
        return Button {
            editLoad = LiftText.load(set.load)
            editReps = "\(set.sides?.left ?? set.reps)"
            editRight = "\(set.sides?.right ?? set.reps)"
            editing = SetEdit(exercise: exercise, set: set)
        } label: {
            HStack(spacing: 8) {
                Text(number).frame(width: column.number, alignment: .leading)
                Text(before).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(LiftText.load(set.load)).frame(width: column.load, alignment: .leading)
                Text(LiftText.reps(set)).lineLimit(1).minimumScaleFactor(0.6).frame(width: repsWidth(exercise), alignment: .leading)
                Image(systemName: "checkmark").foregroundStyle(Theme.train).frame(width: 44)
            }
            .font(Theme.number(15, weight: .regular))
            .opacity(set.isWarmUp ? 0.5 : 0.75)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(LiftText.set(set, mode: exercise.loadMode)), logged")
        .accessibilityHint("Corrects it")
        .accessibilityAddTraits(.isButton)
    }

    /// The exercise whose next set is open, as `LiftPlan.current` chooses.
    func current(_ lasts: [UUID: LiftExercise]) -> UUID? {
        LiftPlan.current(workout, dropping: dropping) { planned($0, last: lasts[$0.id]) }
    }

    private func canWait(_ exercise: LiftExercise, lasts: [UUID: LiftExercise]) -> Bool {
        let group = workout.groupIDs(exercise)
        guard dropping == nil, exercise.working.count < planned(exercise, last: lasts[exercise.id]) else { return false }
        return workout.exercises.contains { other in
            !group.contains(other.id) && !workout.isLater(other) && other.working.count < planned(other, last: lasts[other.id])
        }
    }

    private func moveLater(_ exercise: LiftExercise, _ later: Bool) {
        focus = nil
        if data.changeLift(workout, "Updating the session", { try $0.queue(exercise.id, later: later) }), later {
            toast = UndoToast(text: "Moved to the end") { [data, workout] in
                data.changeLift(workout, "Restoring the order") { try $0.queue(exercise.id, later: false) }
            }
        }
    }

    private func returnRow(_ exercise: LiftExercise, remaining: Int, last: LiftExercise?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(remaining) \(remaining == 1 ? "set" : "sets") left" +
                 (before(exercise, last: last).map { " · Last time " + $0 } ?? ""))
                .font(.subheadline)
            HStack(spacing: 20) {
                Button("Continue") { moveLater(exercise, false) }
                if exercise.sets.isEmpty { Button("Swap") { swapping = exercise } }
                Button("Skip") { data.changeLift(workout, "Skipping") { try $0.skipRemaining(exercise.id) } }
            }.buttonStyle(TapArea()).foregroundStyle(Theme.train)
        }.listRowBackground(Theme.surface)
    }

    /// Ways past a stall before the first set: another exercise today, 10% lighter, or more reps at
    /// last time's load. Each only fills the set in; nothing changes by itself.
    private func stallRow(_ exercise: LiftExercise, last: LiftExercise?) -> some View {
        let help = StallHelp(exercise, last: last, gear: gear)
        return VStack(alignment: .leading, spacing: 4) {
            Text(LiftText.stall(.stalled) ?? "").font(.subheadline)
            SideBySide(spacing: 18, from: .xLarge) {
                if exercise.sets.isEmpty { Button("Swap") { swapping = exercise } }
                if let lighter = help.lighter {
                    Button("Lighter: \(LiftText.load(lighter)) \(exercise.unit.rawValue)") { fill(exercise, load: lighter, reps: help.reps) }
                }
                if let more = help.moreReps, let load = help.load {
                    Button("Try \(more)\(exercise.loadMode == .timed ? " s" : " reps")") { fill(exercise, load: load, reps: more) }
                }
            }.buttonStyle(TapArea()).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.train).lineLimit(1)
        }.listRowBackground(Theme.surface)
    }

    /// Last time's matching set or warm-up; nil when there was none.
    func before(_ exercise: LiftExercise, last: LiftExercise?) -> String? {
        let sets = (isWarmingUp(exercise) ? last?.warmUps : last?.working) ?? []
        let index = isWarmingUp(exercise) ? exercise.warmUps.count : exercise.working.count
        return sets.indices.contains(index) ? LiftText.set(sets[index], mode: exercise.loadMode) : nil
    }

    private func nextBlock(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) -> some View {
        let id = exercise.id
        let warmUp = isWarmingUp(exercise)
        let drop = dropping == id
        let values = entered(exercise, suggestion: suggestion)
        let right = exercise.perSide == true ? NextSetBlock<Field>.Right(
            text: Binding(get: { rightText[id] ?? "" }, set: { rightText[id] = $0; clearProblem(id) }),
            prompt: sides(exercise, left: values.reps).map { "\($0.right)" }, field: .right(id)) : nil
        let holdSide: String? = exercise.perSide != true ? nil : timesRight(exercise) ? "right" : "left"
        let leftTitle = warmUp || drop || Superset.partner(of: exercise, in: workout.exercises) != nil ? nil
            : LiftPlan.setsLeftTitle(planned(exercise, last: last) - exercise.working.count)
        return NextSetBlock(
            title: warmUp ? "Warm-up" : drop ? "Drop set" : "Set \(exercise.working.count + 1)", isWarmUp: warmUp, isDrop: drop,
            last: before(exercise, last: last), unit: exercise.unit, loadMode: exercise.loadMode,
            load: Binding(get: { loadText[id] ?? "" }, set: { loadText[id] = $0; clearProblem(id) }),
            reps: Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0; clearProblem(id) }),
            right: right, suggestion: suggestion,
            loadSteps: (down: gear.jump(values.load, up: false, mode: exercise.loadMode, unit: exercise.unit),
                        up: gear.jump(values.load, up: true, mode: exercise.loadMode, unit: exercise.unit)),
            focus: $focus, loadField: .load(id), repsField: .reps(id),
            toggleWarmUp: { toggleWarmUp(id) },
            step: { part, up in change(exercise, values, part, up: up) },
            hold: exercise.loadMode == .timed ? (start: holdStart(exercise), side: holdSide, toggle: { toggleHold(exercise) }) : nil,
            log: { log(exercise, last: last, suggestion: suggestion) },
            logDrop: warmUp || (exercise.loadMode == .timed && entered(exercise, suggestion: suggestion).load == 0) ? nil : { log(exercise, last: last, suggestion: suggestion, thenDrop: true) },
            logSetsLeft: leftTitle.map { title in (title: title, action: { logSetsLeft(exercise, last: last, suggestion: suggestion) }) }
        )
        .listRowBackground(Theme.surface.overlay(Theme.train.opacity(0.14)))
        .id(Self.nextSetID)
        .task(id: holdStarted) { await signalHold(exercise, target: entered(exercise, suggestion: suggestion).reps) }
    }

    private func nextRow(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) -> some View {
        let id = exercise.id
        let index = exercise.working.count
        let warmUp = isWarmingUp(exercise)
        let before = self.before(exercise, last: last) ?? "—"
        return HStack(spacing: 8) {
            Button { toggleWarmUp(id) } label: {
                Text(warmUp ? "W" : "\(index + 1)").foregroundStyle(warmUp ? Theme.yellow : Theme.text)
                    .frame(width: column.number, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(warmUp ? "Warm-up" : "Set \(index + 1)")
            .accessibilityHint(warmUp ? "Makes it a counted set" : "Makes it a warm-up")
            Text(before).font(Theme.number(15, weight: .regular)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("Load", text: Binding(get: { loadText[id] ?? "" }, set: { loadText[id] = $0 }),
                      prompt: Text(suggestion.map { LiftText.load($0.load) } ?? exercise.unit.rawValue))
                .keyboardType(.decimalPad)
                .focused($focus, equals: .load(id))
                .frame(width: column.load)
            TextField(LiftText.repsUnit(exercise.loadMode).capitalizedFirst, text: Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0 }),
                      prompt: Text(suggestion.map { "\($0.reps)" } ?? (exercise.loadMode == .timed ? "sec" : "reps")))
                .keyboardType(.numberPad)
                .focused($focus, equals: .reps(id))
                .frame(width: column.reps)
                .accessibilityLabel(LiftText.repsUnit(exercise.loadMode).capitalizedFirst + (exercise.perSide == true ? ", left side" : ""))
            if exercise.perSide == true {
                TextField("Right side", text: Binding(get: { rightText[id] ?? "" }, set: { rightText[id] = $0 }),
                          prompt: Text(sides(exercise, left: entered(exercise, suggestion: suggestion).reps).map { "\($0.right)" } ?? "–"))
                    .keyboardType(.numberPad)
                    .focused($focus, equals: .right(id))
                    .frame(width: column.reps)
            }
            Button { log(exercise, last: last, suggestion: suggestion) } label: {
                Image(systemName: "checkmark.circle").font(Theme.font(30)).foregroundStyle(Theme.train)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(warmUp ? "Log warm-up" : "Log set \(index + 1)")
        }
        .font(Theme.number(17, weight: .semibold))
        .frame(minHeight: 48)
        .listRowBackground(Theme.surface)
    }

    private func laterRow(index: Int, last: LiftExercise?, exercise: LiftExercise) -> some View {
        HStack(spacing: 8) {
            Text("\(index + 1)").frame(width: column.number, alignment: .leading)
            Text(lastText(last, index: index, mode: exercise.loadMode)).frame(maxWidth: .infinity, alignment: .leading)
            Text("").frame(width: column.load)
            Text("").frame(width: repsWidth(exercise))
            Text("").frame(width: 44)
        }
        .font(Theme.number(15, weight: .regular))
        .foregroundStyle(Theme.text2)
    }
}
