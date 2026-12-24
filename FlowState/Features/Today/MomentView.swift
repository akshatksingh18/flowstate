import SwiftUI

struct MomentButton: View {
    var body: some View {
        Button { LaunchRequest.shared.asked = .moment } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) { Image(systemName: "leaf"); Text("Pause") }.fixedSize()
                Image(systemName: "leaf")
            }
        }
        .accessibilityLabel("Pause, take a moment")
    }
}

struct GentleToggle: View {
    let data: ScreenData

    var body: some View {
        Toggle(isOn: Binding(get: { data.preferences.gentle }, set: { value in
            data.setPreferences { $0.setGentle(value, on: Day(.now)) }
        })) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Gentle mode")
                Text(data.preferences.gentle && data.preferences.gentleMode != true ? "Until tomorrow" :
                     "Meal notes, hidden targets and a break from food and weight reminders.")
                    .font(.footnote).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
            }
        }.tint(Theme.accent)
    }
}

/// Choices and grounding steps live for this presentation only. Saving a note is explicit.
struct MomentView: View {
    let data: ScreenData
    @Environment(\.dismiss) private var dismiss
    @State private var choice: Need?
    @State private var step = 0
    @State private var editing: PersonalNote?
    @State private var notes: [PersonalNote] = []

    private enum Need: String, CaseIterable {
        case hungry = "I’m hungry or unsure"
        case craving = "I’m craving something"
        case stress = "I feel overwhelmed"
        case after = "I’ve already eaten"

        var symbol: String {
            switch self {
            case .hungry: "fork.knife"
            case .craving: "heart"
            case .stress: "wind"
            case .after: "sun.horizon"
            }
        }

        var title: String {
            switch self {
            case .hungry: "It’s okay to eat."
            case .craving: "You have a choice."
            case .stress: "One small thing."
            case .after: "You can keep going."
            }
        }

        var guidance: String {
            switch self {
            case .hungry: "A meal or snack that sounds satisfying is a good place to start."
            case .craving: "It’s okay to enjoy the food you want. You don’t have to earn it."
            case .stress: "What would feel supportive right now? Food, a quiet spot or a familiar voice?"
            case .after: "There’s nothing to make up for. Have your next meal or snack as usual."
            }
        }
    }

    private let steps = ["Feel the surface supporting you.", "Notice a sound nearby.", "Let your shoulders soften."]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let choice {
                        guidance(choice)
                    } else {
                        Text("What’s going on?").font(Theme.display(32)).accessibilityAddTraits(.isHeader)
                        if let message = notes.first(where: { $0.category == .message }) {
                            reminder(message)
                        }
                        Panel {
                            VStack(spacing: 4) {
                                ForEach(Need.allCases, id: \.self) { need in
                                    Button { choice = need } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: need.symbol).frame(width: 24).foregroundStyle(Theme.accent)
                                            Text(need.rawValue).multilineTextAlignment(.leading)
                                            Spacer()
                                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.text2)
                                        }.frame(minHeight: 50).contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                        plan
                        GentleToggle(data: data)
                        if data.preferences.gentleMode != true {
                            Button(data.preferences.gentle ? "Keep Gentle mode on" : "Gentle just for today") {
                                data.setPreferences {
                                    if $0.gentle { $0.setGentle(true, on: Day(.now)) }
                                    else { $0.choose(.gentle, on: Day(.now)) }
                                }
                            }.font(.subheadline)
                        }
                        if !notes.contains(where: { $0.category == .message }) {
                            Button("Leave myself a message", systemImage: "envelope") {
                                editing = PersonalNote(.message, day: Day(.now))
                            }
                        }
                    }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(Theme.gutter)
                    .buttonStyle(TapArea())
            }
            .flowPage().navigationTitle("Take a moment").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if choice != nil {
                    ToolbarItem(placement: .topBarLeading) { Button("Back") { choice = nil; step = 0 } }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .task(id: data.revision) {
            let saved = data.personalNotes()
            notes = saved.filter { $0.category != .meal && $0.category != .memory }
        }
        .sheet(item: $editing) { NoteEditor(data: data, note: $0) }
        .modifier(PrivateSheet())
    }

    private var plan: some View {
        DisclosureGroup("My support plan") {
            VStack(alignment: .leading, spacing: 4) {
                ForEach([PersonalNote.Category.message, .idea, .activity, .companion], id: \.self) { category in
                    let items = notes.filter { $0.category == category }
                    ForEach(items.prefix(category == .idea ? 5 : 1)) { reminder($0) }
                    if items.isEmpty || category == .idea {
                        Button(Self.adding(category), systemImage: "plus") {
                            editing = PersonalNote(category, day: Day(.now))
                        }
                    }
                }
                Text("Tap a note to change or delete it. Only you decide when to reach out.")
                    .font(.footnote).foregroundStyle(Theme.text2)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
        }
    }

    private static func adding(_ category: PersonalNote.Category) -> String {
        switch category {
        case .idea: "Add a food I enjoy"
        case .message: "Leave myself a message"
        default: category.rawValue
        }
    }

    private func reminder(_ note: PersonalNote) -> some View {
        Button { editing = note } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(note.category.rawValue).font(.caption).foregroundStyle(Theme.accent)
                Text(note.text).lineLimit(3).multilineTextAlignment(.leading)
            }
        }.buttonStyle(TapArea()).accessibilityHint("Edit note")
    }

    @ViewBuilder
    private func guidance(_ need: Need) -> some View {
        Text(need.title).font(Theme.display(32)).accessibilityAddTraits(.isHeader)
        Text(need.guidance).font(.title3).fixedSize(horizontal: false, vertical: true)
        if let saved = notes.first(where: { $0.category == .helped }) { reminder(saved) }
        if need == .hungry || need == .craving {
            DetailSection("Foods I enjoy", symbol: "fork.knife") {
                ForEach(notes.filter { $0.category == .idea }.prefix(5)) { item in
                    Button { editing = item } label: { Text(item.text).multilineTextAlignment(.leading) }
                }
                Button("Save an idea", systemImage: "plus") { editing = PersonalNote(.idea, day: Day(.now)) }
            }
        }
        if let activity = notes.first(where: { $0.category == .activity }) { reminder(activity) }
        if step == 0 {
            Button("Try grounding", systemImage: "leaf") { step = 1 }.buttonStyle(.bordered)
        } else {
            Panel {
                VStack(alignment: .leading, spacing: 14) {
                    Text(steps[step - 1]).font(.headline)
                    Button(step == steps.count ? "Finish" : "Next") { step = step == steps.count ? 0 : step + 1 }
                }
            }
        }
        Button("Remember what helped", systemImage: "bookmark") { editing = PersonalNote(.helped, day: Day(.now)) }
        DetailSection("More support", symbol: "person.2") {
            VStack(alignment: .leading, spacing: 12) {
                if let companion = notes.first(where: { $0.category == .companion }) { reminder(companion) }
                Text("You could ask someone you trust, “Can you keep me company for a bit?”")
                Text("If eating often feels out of control or upsetting, a clinician who understands eating difficulties can help.")
            }
        }
    }
}
