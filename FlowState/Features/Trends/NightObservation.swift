import SwiftUI

struct NightObservation: View {
    let data: ScreenData
    let sync: HealthSync
    @State private var selection = ""
    @State private var showing = false
    @State private var logs = TagLogs()

    private var choices: [String] { TagName.tappable(own: data.preferences.ownTags ?? []) + TagName.automatic }

    var body: some View {
        let prefs = data.preferences
        if prefs.hideObservation == true {
            Button("Show personal experiments") { data.setPreferences { $0.hideObservation = false } }.buttonStyle(TapArea())
        } else {
            Button("Personal experiment", systemImage: "tag") { showing = true }
                .buttonStyle(TapArea())
                .sheet(isPresented: $showing) {
                    NavigationStack {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                if let tag = prefs.observationTag, let start = prefs.observationStart {
                                    results(tag, start)
                                    Button("End observation") {
                                        data.setPreferences { $0.observationTag = nil; $0.observationStart = nil }
                                    }
                                } else {
                                    Text("Does sleep duration differ on nights with this tag?").font(Theme.display(26))
                                    Picker("Night tag", selection: $selection) {
                                        Text("Choose a tag").tag("")
                                        ForEach(choices, id: \.self) { Text(TagName.shown($0)).tag($0) }
                                    }
                                    Text("Add your own tags in Log → Night tags. Use the same tag for 14 nights when it applies.")
                                        .foregroundStyle(Theme.text2)
                                    Button("Start a 14-night observation") {
                                        data.setPreferences {
                                            $0.observationTag = selection
                                            $0.observationStart = Day(DemoMode.now).adding(days: 1)
                                        }
                                    }.disabled(selection.isEmpty)
                                }
                                Button("Hide this topic") {
                                    showing = false
                                    data.setPreferences { $0.hideObservation = true }
                                }
                                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                            }.buttonStyle(TapArea()).padding()
                        }
                        .flowPage().navigationTitle("Personal experiment")
                        .toolbar { Button("Done") { showing = false } }
                        .task(id: data.revision) {
                            if let start = data.preferences.observationStart {
                                logs = data.tagLogs(endingOn: start.adding(days: 13), days: 14)
                            }
                        }
                    }
                }
        }
    }

    @ViewBuilder private func results(_ tag: String, _ start: Day) -> some View {
        let history = ScoreHistory(sync.history)
        let days = (0..<14).map { start.adding(days: $0) }.filter { $0 <= Day(DemoMode.now) }
        let rows = days.compactMap { day -> ObservationSample? in
            guard let sleep = history[day]?.sleep?.asleepSeconds else { return nil }
            if TagName.fromFood.contains(tag) && !logs.night(day, history: history).foodLogged { return nil }
            let effective = logs.onNight(day, history: history).effective
            return ObservationSample(day: day, seconds: sleep, tags: effective)
        }
        let withTag = rows.filter { $0.tags.contains(tag) }
        let other = rows.filter { !$0.tags.contains(tag) }
        Text(TagName.shown(tag)).font(Theme.display(28))
        Text(Format.dateRange(start, start.adding(days: 13)))
        Text("\(withTag.count) tagged · \(other.count) without this tag · \(days.count - rows.count) missing")
        if let difference = ObservationSample.difference(withTag, other) {
            Text(Format.signedDuration(difference) + " asleep on tagged nights").font(.headline)
            Text("\(withTag.filter { $0.tags.count > 1 }.count) tagged nights had other tags. The sample is small and can’t establish a cause.")
        } else {
            Text("A comparison needs at least \(TagEffect.minimumNights) recorded nights in each group.")
        }
        ForEach(rows, id: \.day) { row in
            RowView(item: RowItem(Format.shortDate(row.day), sub: row.tags.map(TagName.shown).joined(separator: ", "), value: Format.hoursMinutes(row.seconds)))
        }
    }
}

struct ObservationSample {
    let day: Day
    let seconds: TimeInterval
    let tags: [String]

    static func difference(_ tagged: [Self], _ others: [Self]) -> TimeInterval? {
        guard tagged.count >= TagEffect.minimumNights, others.count >= TagEffect.minimumNights,
              let first = Statistics.mean(tagged.map(\.seconds)), let second = Statistics.mean(others.map(\.seconds)) else { return nil }
        return first - second
    }
}
