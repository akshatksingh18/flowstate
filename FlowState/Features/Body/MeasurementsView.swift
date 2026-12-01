import SwiftUI

/// Today's tape session: every site on one form in the chosen length unit (stored in inches),
/// last time's value in grey. A blank
/// site is skipped. Measuring again on the same day edits that day's session.
struct MeasurementsView: View {
    let data: ScreenData
    /// Newest first.
    let sessions: [BodyMeasurement]
    let onDone: () -> Void

    @State private var fields: [BodySite: String]
    @State private var tried = false
    private let today = Day(.now)
    private let length: Preferences.LengthUnit

    init(data: ScreenData, sessions: [BodyMeasurement], onDone: @escaping () -> Void) {
        self.data = data
        self.sessions = sessions
        self.onDone = onDone
        let length = data.preferences.length
        self.length = length
        let todays = sessions.first { $0.day == Day(.now) }
        _fields = State(initialValue: Dictionary(uniqueKeysWithValues: BodySite.allCases.map { site in
            (site, todays?[site].map { Self.shown($0, length) } ?? "")
        }))
    }

    var body: some View {
        Form {
            Section {
                ForEach(BodySite.allCases, id: \.self) { site in
                    HStack {
                        Text(site.name)
                        TextField(previous(site).map { Self.shown($0.value, length) } ?? "—",
                                  text: Binding(get: { fields[site] ?? "" }, set: { fields[site] = $0 }))
                            .accessibilityLabel(site.name)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.number(15, weight: .regular))
                            .foregroundStyle(FoodForm.isValid(fields[site] ?? "") ? Theme.text : Theme.red)
                    }
                }
            } header: {
                HStack {
                    Text(Format.weekday(today, wide: true) + ", " + Format.shortDate(today))
                    Spacer()
                    Text(length == .cm ? "centimetres" : "inches")
                }
            } footer: {
                Text(footer).foregroundStyle(problem == nil ? Theme.text2 : Theme.red)
            }
            .listRowBackground(Theme.surface)

            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle("Measurements")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onDone) }
            ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
        }
    }

    /// The latest earlier session that measured `site`.
    private func previous(_ site: BodySite) -> (day: Day, value: Double)? {
        sessions.first { $0.day < today && $0[site] != nil }.flatMap { session in session[site].map { (day: session.day, value: $0) } }
    }

    private var todays: BodyMeasurement? { sessions.first { $0.day == today } }

    /// What was typed, in inches.
    private var typed: [BodySite: Double] {
        fields.compactMapValues { FoodForm.number($0).map(length.inches) }
    }

    /// A stored inch value in `length`; centimetres to one decimal, as inches convert inexactly.
    private static func shown(_ inches: Double, _ length: Preferences.LengthUnit) -> String {
        let value = length.value(fromInches: inches)
        return FoodForm.text(length == .cm ? (value * 10).rounded() / 10 : value)
    }

    private var problem: String? {
        let bad = BodySite.allCases.filter { !FoodForm.isValid(fields[$0] ?? "") }
        if !bad.isEmpty { return "Type a number for \(bad.map(\.name).joined(separator: ", "))." }
        if tried, typed.isEmpty { return "Type at least one measurement." }
        return nil
    }

    private var footer: String {
        if let problem { return problem }
        let last = sessions.first { $0.day < today }.map { " (\(Format.shortDate($0.day)))" } ?? ""
        return "Grey shows last time\(last). Leave a site blank to skip it; only typed sites are saved."
    }

    private func save() {
        tried = true
        guard problem == nil else { return }
        let session = BodyMeasurement(id: todays?.id ?? UUID(), day: today, recordedAt: .now, inches: typed)
        if data.save(session) { onDone() }
    }
}
