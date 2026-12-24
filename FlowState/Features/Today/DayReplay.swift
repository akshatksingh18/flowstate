import SwiftUI

struct ReplayMoment {
    let time: Date
    let title: String
    let source: String
    var meal: FoodEntry?

    static func ordered(sleepEnd: Date?, meals: [FoodEntry], water: [WaterDrink], done: [TodayDone],
                        moods: [MoodLog] = [], lifts: [LiftWorkout] = [], notes: [PersonalNote] = []) -> [Self] {
        var events: [Self] = []
        for note in notes where note.inReplay {
            events.append(Self(time: note.date, title: note.text, source: note.category.rawValue))
        }
        if let sleepEnd { events.append(Self(time: sleepEnd, title: "Woke up", source: "Apple Health · Sleep")) }
        for entry in meals {
            let coffee = (entry.nutrients.caffeine ?? 0) > 0 ? " · Caffeine" : ""
            events.append(Self(time: entry.eatenAt, title: entry.name, source: "Food diary" + coffee, meal: entry))
        }
        for drink in water {
            events.append(Self(time: drink.drankAt, title: "Water", source: "\(Format.number(drink.millilitres)) ml"))
        }
        for workout in done {
            let lift = lifts.first { $0.startedAt == workout.start }
            let note = lift?.notes.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            events.append(Self(time: workout.start, title: workout.name, source: note.isEmpty ? "Workout" : "Lift notes · " + note))
        }
        for mood in moods {
            events.append(Self(time: mood.time, title: mood.feeling.words, source: "Apple Health · State of Mind"))
        }
        return events.sorted { $0.time < $1.time }
    }
}

struct DayReplay: View {
    let data: ScreenData
    let sync: HealthSync
    @State private var day: Day
    @State private var position = 0.0
    @State private var events: [ReplayMoment] = []
    @State private var tags: [String] = []
    @State private var comparing = false
    @State private var other: Day
    @State private var comparison: [ReplayMoment] = []
    @State private var previousMeals: [MealSlot: [FoodPicker.PastMeal]] = [:]
    @State private var editing: FoodEntry?

    init(data: ScreenData, sync: HealthSync, initial: Day, comparing previous: Day? = nil) {
        self.data = data
        self.sync = sync
        _day = State(initialValue: initial)
        _other = State(initialValue: previous ?? initial.adding(days: -1))
        _comparing = State(initialValue: previous != nil)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DayControl(day: $day, history: sync.history, weekday: data.preferences.weekday)
                if day != Day(.now) { Button("Back to today") { day = Day(.now) } }
                Toggle("Compare from wake-up", isOn: $comparing)
                if comparing { aligned }
                if events.isEmpty { Text("No timed entries for this day.").foregroundStyle(Theme.text2) }
                if events.indices.contains(Int(position)) {
                    let current = events[Int(position)]
                    Panel {
                        Text(Format.clock(current.time)).foregroundStyle(Theme.accent)
                        Text(current.title).font(Theme.display(28))
                        Text(current.source).font(.subheadline).foregroundStyle(Theme.text2)
                        if let meal = current.meal {
                            if let previous = earlier(meal) {
                                Text("Same food · " + Format.shortDate(previous.day) + " → " + Format.shortDate(day))
                                    .font(.caption).padding(.top, 8)
                                Text(FoodModel.amount(previous.amount, previous.unit) + " → " + FoodModel.amount(meal.amount, meal.unit))
                            }
                            SideBySide(spacing: 20, from: .accessibility1) {
                                Button { editing = meal } label: { link("Edit entry") }
                                if let previous = earlier(meal) {
                                    Button { day = previous.day } label: { link("View earlier day") }
                                }
                            }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                    }
                }
                if events.count > 1 {
                    Slider(value: $position, in: 0...Double(events.count - 1), step: 1)
                        .accessibilityLabel("Replay events")
                }
                ForEach(events.indices, id: \.self) { index in
                    let event = events[index]
                    Button { position = Double(index) } label: {
                        PlanEvent(title: Format.clock(event.time), symbol: index == Int(position) ? "circle.fill" : "circle") {
                            Text(event.title).foregroundStyle(index == Int(position) ? Theme.accent : Theme.text)
                        }
                    }.buttonStyle(.plain)
                }
                if !tags.isEmpty { Text("Night tags · " + tags.map(TagName.shown).joined(separator: ", ")) }
                SourceNote(sync: sync)
                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
            }.padding(Theme.gutter)
        }
        .flowPage().navigationTitle("Replay a day")
        .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) {
            let history = ScoreHistory(sync.history)
            events = moments(day)
            previousMeals = data.pastMeals(before: day)
            tags = data.tagLogs(endingOn: day, days: 1).onNight(day, history: history).effective
            position = 0
        }
        .sheet(isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            if let editing {
                NavigationStack {
                    FoodAmountView(data: data, mode: .edit(editing), day: day, left: data.left(on: day)) { self.editing = nil }
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { self.editing = nil } } }
                }
            }
        }
    }
    /// A text button tall enough to tap.
    private func link(_ words: String) -> some View {
        Text(words).frame(minHeight: 44).contentShape(Rectangle())
    }

    private func earlier(_ meal: FoodEntry) -> FoodEntry? {
        for group in previousMeals[meal.slot] ?? [] {
            let matches = group.entries.filter {
                $0.unit == meal.unit && $0.foodID == meal.foodID && $0.name.caseInsensitiveCompare(meal.name) == .orderedSame
            }
            if matches.count == 1 { return matches.first }
        }
        return nil
    }

    private func moments(_ date: Day) -> [ReplayMoment] {
        let input = ScoreHistory(sync.history)[date]
        let model = data.today(sync: sync, day: date, now: DemoMode.now)
        return ReplayMoment.ordered(sleepEnd: input?.sleep?.end, meals: data.entries(on: date), water: data.water(on: date),
                                    done: model.done, moods: input?.moods ?? [], lifts: data.lifts().finished,
                                    notes: data.personalNotes(on: date))
    }

    private var aligned: some View {
        let history = ScoreHistory(sync.history)
        return VStack(alignment: .leading, spacing: 8) {
            DayControl(day: $other, history: sync.history, weekday: data.preferences.weekday)
            if other == day { Text("Choose a different day.") }
            else if let wake = history[day]?.sleep?.end, let second = history[other]?.sleep?.end {
                Text("Time from waking").font(.headline)
                HStack(alignment: .top, spacing: 12) {
                    offsets(day, wake, events)
                    offsets(other, second, comparison)
                }
            } else {
                Text("Wake time missing. Comparing by clock time instead.").font(.footnote)
                HStack(alignment: .top, spacing: 12) {
                    offsets(day, nil, events)
                    offsets(other, nil, comparison)
                }
            }
        }.task(id: DayLoad(day: other, revision: sync.revision, writes: data.revision)) { comparison = moments(other) }
    }

    private func offsets(_ date: Day, _ wake: Date?, _ rows: [ReplayMoment]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Format.shortDate(date)).font(.headline)
            if rows.isEmpty { Text("No timed entries").font(.caption) }
            ForEach(rows.indices, id: \.self) { index in
                let event = rows[index]
                let time = wake.map { Format.signedDuration(event.time.timeIntervalSince($0)) } ?? Format.clock(event.time)
                Text(time + " · " + event.title)
                    .font(.subheadline)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SourceNote: View {
    let sync: HealthSync
    @State private var problem: String?
    @State private var connecting = false

    var body: some View {
        let unasked = HealthProbe.shared.isUnasked && !DemoMode.isOn
        DetailSection("Data sources", symbol: "info.circle") {
            Panel("Apple Health", trailing: sync.isSyncing ? "Syncing" : nil) {
                Text(sync.lastSync.map { "Last sync · " + Format.stamp($0) } ?? "No completed sync yet")
                Text(unasked ? "Not connected" : sync.status).font(.footnote).foregroundStyle(Theme.text2)
                Text("Steps and sleep come from Health. Sleep stages and recovery are estimates. Meals, tags and lifts come from your log.")
                    .font(.footnote).padding(.top, 8)
                if unasked {
                    Button { connect() } label: {
                        Label("Connect Apple Health", systemImage: "heart")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(Theme.accent).disabled(connecting)
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(Theme.red) }
            }
        }
    }

    private func connect() {
        connecting = true
        Task {
            problem = await HealthProbe.shared.requestAccess()
            connecting = false
        }
    }
}

struct StepDetail: View {
    let sync: HealthSync
    let day: Day

    var body: some View {
        let hours = StrainModel.hours(ScoreHistory(sync.history)[day]?.hourlySteps, day: day, calendar: .current)
        ScrollView {
            VStack(spacing: 16) {
                Panel(Format.shortDate(day), footer: StrainModel.stepsSentence(hours)) {
                    if hours.isEmpty { Text("No hourly readings.") }
                    else {
                        DailyBarChart(bars: hours.map { hour in
                            DailyBarChart.Bar(id: "\(hour.hour)", label: hour.label, value: hour.steps,
                                              color: Theme.accent, when: "From \(hour.label)")
                        }, labelEvery: 6)
                    }
                }
                SourceNote(sync: sync)
            }.padding(Theme.gutter)
        }.flowPage().navigationTitle("Steps by hour")
    }
}
