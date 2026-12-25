import SwiftUI

/// The lock on the app's root sits behind presented sheets.
struct PrivateSheet: ViewModifier {
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        let lock = AppLock.shared
        let hidden = lock.isLocked || (lock.isOn && phase != .active)
        content
            .accessibilityHidden(hidden)
            .overlay { if hidden { LockCover(lock: lock) } }
            .interactiveDismissDisabled(hidden)
    }
}

struct NoteEditor: View {
    let data: ScreenData
    @State var note: PersonalNote
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @FocusState private var focused: Bool
    private let existing: Bool

    init(data: ScreenData, note: PersonalNote) {
        self.data = data
        _note = State(initialValue: note)
        existing = !note.text.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(Format.shortDate(note.day)).foregroundStyle(Theme.text2)
                    TextField(note.category.prompt, text: $note.text, axis: .vertical)
                        .lineLimit(4...12).focused($focused)
                        .padding().background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    if note.category == .helped || note.category == .message {
                        Text("Your latest note here appears in Take a moment.").font(.subheadline)
                    } else if note.category == .idea {
                        Text("You can find this idea in Pause.").font(.subheadline)
                    }
                    Text("Saved in FlowState and its encrypted backups.").font(.footnote).foregroundStyle(Theme.text2)
                    if existing {
                        Button("Delete note", role: .destructive) { confirming = true }
                            .foregroundStyle(Theme.red).buttonStyle(TapArea())
                            .confirmationDialog("Delete this note?", isPresented: $confirming, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) { if data.removeNote(note) { dismiss() } }
                            }
                    }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }.padding(Theme.gutter)
            }
            .flowPage().keepsTyping(note.text).navigationTitle(note.category.rawValue).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    SheetButton("Save", disabled: note.trimmed.isEmpty) { if data.saveNote(note) { dismiss() } }
                }
            }
            .onAppear { focused = true }
        }
        .modifier(PrivateSheet())
    }
}

struct PersonalNotesView: View {
    let data: ScreenData
    @State private var search = ""
    @State private var notes: [PersonalNote] = []
    @State private var editing: PersonalNote?

    var body: some View {
        let filtered = notes.filter { $0.matches(search) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if filtered.isEmpty {
                    ContentUnavailableView(search.isEmpty ? "Save a thought with +" : "No matching notes",
                                           systemImage: "book")
                }
                ForEach(filtered) { note in
                    Button { editing = note } label: {
                        Panel {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(note.category.rawValue + " · " + Format.shortDate(note.day))
                                    .font(.caption).foregroundStyle(Theme.accent)
                                Text(note.text).multilineTextAlignment(.leading).lineLimit(4)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.buttonStyle(.plain)
                }
                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
            }.padding(Theme.gutter)
        }
        .flowPage().navigationTitle("My notes")
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a note")
        .toolbar {
            Menu {
                ForEach(PersonalNote.Category.allCases, id: \.self) { category in
                    Button(category.rawValue) { editing = PersonalNote(category, day: Day(.now)) }
                }
            } label: { Label("New note", systemImage: "plus") }
        }
        .task(id: data.revision) { notes = data.personalNotes() }
        .sheet(item: $editing) { NoteEditor(data: data, note: $0) }
    }
}

struct NotePanel: View {
    let data: ScreenData
    let day: Day
    let category: PersonalNote.Category
    @State private var editing: PersonalNote?
    @State private var notes: [PersonalNote] = []

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                Button(category == .meal ? "Add a meal note" : "Save a highlight", systemImage: "square.and.pencil") {
                    editing = PersonalNote(category, day: day)
                }.frame(minHeight: 44)
                ForEach(notes) { note in
                    Button { editing = note } label: {
                        Text(note.text).lineLimit(3).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        .task(id: DayLoad(day: day, revision: data.revision)) {
            notes = data.personalNotes(on: day).filter { $0.category == category }
        }
        .sheet(item: $editing) { NoteEditor(data: data, note: $0) }
    }
}

struct NotesLink: View {
    let data: ScreenData
    var body: some View {
        NavigationLink { PersonalNotesView(data: data) } label: { Label("My notes", systemImage: "note.text") }
            .buttonStyle(TapArea())
    }
}
