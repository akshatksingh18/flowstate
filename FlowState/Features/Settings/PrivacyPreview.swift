import SwiftUI

struct BodyStartPicker: View {
    let data: ScreenData

    var body: some View {
        // A menu picker outside a form shows only its value, so the row names it.
        HStack {
            Text("Open Body on")
            Spacer()
            picker
        }
    }

    private var picker: some View {
        Picker("Open Body on", selection: Binding(get: { data.preferences.bodyStart ?? .weight },
                                                 set: { value in data.setPreferences { $0.bodyStart = value } })) {
            ForEach(Preferences.BodyStart.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.menu)
    }
}

struct PrivacyPreview: View {
    let initiallyQuiet: Bool
    @State private var showing = false

    var body: some View {
        Button("Preview visibility", systemImage: "eye") { showing = true }
            .sheet(isPresented: $showing) { VisibilityExamples(quiet: initiallyQuiet) }
    }
}

struct VisibilityExamples: View {
    @State var quiet: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("Example mode", selection: $quiet) {
                        Text("Standard").tag(false)
                        Text("Quiet").tag(true)
                    }.pickerStyle(.segmented)
                    Text("Sample screens only. Switching here leaves your settings unchanged.").font(.subheadline)
                    Panel("Today") {
                        Label("Push · 35 min", systemImage: "dumbbell")
                        Text(quiet ? "Log food" : "1,314 kcal left · Recovery 58")
                    }
                    Panel("Widget after refresh") {
                        Label("Lift day · Push", systemImage: "calendar")
                        if !quiet { Text("Sleep 85 · Recovery 58 · Strain 9.6") }
                    }
                    Panel("Reminders") {
                        Label(quiet ? "Weight reminders paused" : "Log morning weight", systemImage: "bell")
                        Text("Previously delivered notifications may remain visible.")
                    }
                    Panel("Detailed records") {
                        Text("Opening individual records, charts, photos or exports can reveal values in either mode.")
                        Text("Use Face ID under Health and privacy for access control.")
                    }
                }.padding(Theme.gutter)
            }
            .flowPage().navigationTitle("Visibility preview").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
