import SwiftUI

/// The selected date is captured at presentation, even across midnight or tab changes.
struct QuickLog: View {
    let data: ScreenData
    let sync: HealthSync
    var day = Day(.now)
    @Environment(\.openLifts) private var openLifts
    @AppStorage("recentLogActions") private var recent = ""
    @State private var sheet: Entry?
    @State private var toast: UndoToast?

    private struct Entry: Identifiable {
        enum Kind: String { case food, weight, tags, settings, water, workout, repeatMeal }
        let id = UUID()
        let kind: Kind
        let day: Day
    }

    private var actions: [Entry.Kind] {
        var available: [Entry.Kind] = [.food, .water, .tags]
        if day == Day(.now) { available += [.weight, .workout] }
        if data.preferences.gentle { available.removeAll { $0 == .weight } }
        if !data.preferences.gentle && data.preferences.style(on: day) == .busy { available.insert(.repeatMeal, at: 0) }
        let previous = recent.split(separator: ",").compactMap { Entry.Kind(rawValue: String($0)) }.filter { available.contains($0) }
        return previous + available.filter { !previous.contains($0) }
    }

    var body: some View {
        Menu {
            Section(Format.dayTitle(day, today: Day(.now))) {
                ForEach(actions, id: \.self) { kind in
                    switch kind {
                    case .repeatMeal: Button("Repeat a meal", systemImage: "arrow.clockwise") { show(kind) }
                    case .food: Button(data.preferences.gentle ? "Meal note" : "Food", systemImage: "fork.knife") { show(kind) }
                    case .water: Button("Water", systemImage: "drop") { show(kind) }
                    case .tags: Button("Night tags", systemImage: "tag") { show(kind) }
                    case .weight: Button(data.preferences.quiet ? "Enter weight" : "Weigh in", systemImage: "scalemass") { show(kind) }
                    case .workout: Button("Workout", systemImage: "dumbbell") { show(kind) }
                    case .settings: EmptyView()
                    }
                }
            }
            if day != Day(.now) {
                Button(data.preferences.gentle ? "Meal note for today" : "Log food for today") { sheet = Entry(kind: .food, day: Day(.now)) }
            }
            Button("Take a moment", systemImage: "leaf") { LaunchRequest.shared.asked = .moment }
            Button("Settings", systemImage: "slider.horizontal.3") { show(.settings) }
        } label: {
            HStack(spacing: 4) { Image(systemName: "plus"); Text("Log") }
        }
        .accessibilityLabel("Log for " + Format.dayTitle(day, today: Day(.now)))
        .sheet(item: $sheet) { item in
            switch item.kind {
            case .repeatMeal:
                BusyMealPicker(data: data, day: item.day) { _ in
                    sheet = nil
                    Haptics.saved()
                }
            case .workout: EmptyView()
            case .food:
                if data.preferences.gentle {
                    NoteEditor(data: data, note: PersonalNote(.meal, day: item.day))
                } else {
                    FoodAddView(data: data, day: item.day, start: .search, left: data.left(on: item.day))
                }
            case .weight:
                WeighInView(data: data, last: data.preferences.quiet ? nil : data.weighIns().max { $0.measuredAt < $1.measuredAt }) {
                    sheet = nil
                }
            case .settings:
                NavigationStack { SettingsView(sync: sync, data: data).toolbar { Button("Done") { sheet = nil } } }
            case .water, .tags:
                NavigationStack {
                    ScrollView {
                        if item.kind == .water {
                            WaterPanel(data: data, day: item.day, units: data.preferences.units, toast: $toast).padding()
                        } else {
                            let tags = LastNightTags.make(day: item.day, logs: data.tagLogs(endingOn: item.day, days: 1),
                                                          history: ScoreHistory(sync.history), own: data.preferences.ownTags ?? [])
                            LastNightCard(data: data, tags: tags, isToday: item.day == Day(.now), closesAtNoon: false, toast: $toast) {}.padding()
                        }
                        if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                    }
                    .flowPage().undoToast($toast)
                    .navigationTitle(Format.dayTitle(item.day, today: Day(.now)))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { sheet = nil } }
                }
            }
        }
    }

    private func show(_ kind: Entry.Kind) {
        if kind != .settings {
            let last = recent.split(separator: ",").map(String.init).first { $0 != kind.rawValue }
            recent = [kind.rawValue, last].compactMap { $0 }.joined(separator: ",")
        }
        if kind == .workout { openLifts(); return }
        toast = nil
        sheet = Entry(kind: kind, day: day)
    }
}

struct DisplayPreferences: View {
    let data: ScreenData

    var body: some View {
        let prefs = data.preferences
        Panel("Display", footer: prefs.gentle ? "Turn off Gentle mode to return to your previous display." : "Quiet mode hides weight, calories, scores and streaks on the main screens. Detailed records may show values.") {
            VStack(alignment: .leading, spacing: 12) {
                GentleToggle(data: data)
                if !prefs.gentle { standardDisplay(prefs) }
            }
            .font(Theme.font(15))
        }
    }

    @ViewBuilder private func standardDisplay(_ prefs: Preferences) -> some View {
        Text("Show first on Today")
        Picker("Show first", selection: Binding(get: { prefs.openingFocus ?? .auto }, set: { focus in
            data.setPreferences { $0.openingFocus = focus }
        })) {
            ForEach(Preferences.Focus.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented)
        Toggle("Quiet mode", isOn: Binding(get: { prefs.quiet }, set: { quiet in
            data.setPreferences { $0.setQuiet(quiet) }
        }))
        PrivacyPreview(initiallyQuiet: prefs.quiet)
        BodyStartPicker(data: data)
        if prefs.quiet {
            Menu(prefs.quietUntil.map { "Quiet until " + Format.shortDate($0) } ?? "Until I turn it off") {
                Button("Until tomorrow") { data.setPreferences { $0.setQuiet(true, until: Day(.now).adding(days: 1)) } }
                Button("For seven days") { data.setPreferences { $0.setQuiet(true, until: Day(.now).adding(days: 7)) } }
                Button("Until I turn it off") { data.setPreferences { $0.setQuiet(true) } }
            }
        }
    }
}
