import SwiftUI

/// Every tape session, newest first. Tap one to correct it, swipe to delete, as in the weigh-ins.
struct MeasurementSessionsView: View {
    let data: ScreenData

    @State private var sessions: [BodyMeasurement] = []
    @State private var correcting: BodyMeasurement?
    @State private var loaded = false

    var body: some View {
        List {
            if !sessions.isEmpty {
                Section {
                    ForEach(sessions, id: \.id) { session in
                        Button { correcting = session } label: {
                            RowView(item: RowItem(Format.dayTitle(session.day, today: Day(.now)),
                                                  sub: Self.line(session, data.preferences.length)))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .swipeActions {
                            Button(role: .destructive) { data.deleteMeasurement(session.id) } label: { Label("Delete", systemImage: "trash") }.tint(.red)
                        }
                    }
                } footer: {
                    Text("Tap a day to correct it, swipe to delete.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }
            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .listGutter()
        .tabPage()
        .navigationTitle("All measurements")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if loaded, sessions.isEmpty { Text("No measurements yet. Add them on the Body page.").foregroundStyle(Theme.text2) }
        }
        .task(id: data.revision) {
            sessions = data.bodyMeasurements()
            loaded = true
        }
        .sheet(item: $correcting) { session in
            NavigationStack {
                MeasurementsView(data: data, sessions: sessions, correcting: session) { correcting = nil }
            }
        }
    }

    /// "Waist at navel 33.0 · Hips 38.0 in", the measured sites in the form's order.
    static func line(_ session: BodyMeasurement, _ length: Preferences.LengthUnit, locale: Locale = .current) -> String {
        BodySite.allCases.compactMap { site in
            session[site].map { "\(site.name) \(Format.number(length.value(fromInches: $0), digits: 1, locale: locale))" }
        }.joined(separator: " · ") + " " + length.rawValue
    }
}
