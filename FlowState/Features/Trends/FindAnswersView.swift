import SwiftUI

struct FindAnswersView: View {
    let data: ScreenData
    let sync: HealthSync
    @State private var query = ""
    @State private var answers: RecordAnswers?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let answers {
                    if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Try a question").font(.headline)
                        Panel {
                            ForEach(answers.questions, id: \.self) { question in
                                Button { query = question.rawValue } label: {
                                    HStack {
                                        Text(question.rawValue).multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName: "arrow.up.left").font(.caption)
                                    }.frame(minHeight: 46).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }
                        if let last = answers.sessions.first?.exercises.first(where: { !$0.working.isEmpty }) {
                            Button("Last time · " + last.name) { query = last.name }.buttonStyle(TapArea())
                        }
                    } else {
                        let rows = answers.results(query)
                        if rows.isEmpty {
                            ContentUnavailableView("No matching records yet", systemImage: "magnifyingglass",
                                                   description: Text(hint))
                        } else {
                            ForEach(rows.indices, id: \.self) { index in
                                let row = rows[index]
                                if let day = row.day, !data.preferences.gentle {
                                    NavigationLink { DayReplay(data: data, sync: sync, initial: day) } label: {
                                        AnswerRow(answer: row, opens: true)
                                    }.buttonStyle(.plain)
                                } else { AnswerRow(answer: row) }
                            }
                        }
                        Button("All questions") { query = "" }.buttonStyle(TapArea())
                    }
                } else { ProgressView() }
                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(Theme.gutter)
        }
        .flowPage().navigationTitle("Find answers").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: data.preferences.gentle ? "Exercise or muscle" : "Exercise, muscle or food")
        .task(id: [sync.revision, data.revision]) {
            let prefs = data.preferences
            let now = DemoMode.now
            let choices = prefs.gentle ? FoodPicker.Choices.empty : data.foodChoices(on: Day(now), slot: .dinner)
            let names = choices.recipes.map(\.name) + choices.meals.map(\.meal.name) + choices.foods.map(\.name)
            answers = RecordAnswers(now: now, preferences: prefs, lifts: data.lifts().finished, inputs: sync.history,
                                    treadmill: data.treadmillSessions(), food: prefs.gentle ? [] : data.recentEntries(now: now, days: 56),
                                    names: Array(Set(names)).sorted())
        }
    }

    private var hint: String {
        let lower = query.lowercased()
        if lower.contains("busy") { return "Select Busy in Today. Meals from those days appear here." }
        if lower.contains("improv") { return "A trend needs four matching sessions spanning at least three weeks." }
        if lower.contains("over time") || lower.contains("longer") {
            return "A pattern needs at least three timed plans and two thirds running long in eight weeks."
        }
        return data.preferences.gentle ? "Try an exercise name." : "Try an exercise name or food from the past eight weeks."
    }
}

struct AnswerRow: View {
    let answer: RecordAnswers.Answer
    var opens = false
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(answer.title).font(.headline)
                Text(answer.detail).font(.subheadline).foregroundStyle(Theme.text2)
            }
            Spacer()
            if opens { Image(systemName: "chevron.right").foregroundStyle(Theme.trends).font(.caption) }
        }.multilineTextAlignment(.leading).frame(minHeight: 48).contentShape(Rectangle())
    }
}

struct FindAnswersLink: View {
    let data: ScreenData
    let sync: HealthSync
    var body: some View {
        NavigationLink { FindAnswersView(data: data, sync: sync) } label: {
            Label("Find answers", systemImage: "magnifyingglass").frame(minHeight: 44)
        }
    }
}
