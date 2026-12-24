import SwiftUI

/// A tape session, today's or the earlier one being corrected: every site on one form in the chosen length unit (stored in inches),
/// last time's value in grey. A blank
/// site is skipped. Measuring again on the same day edits that day's session.
struct MeasurementsView: View {
    let data: ScreenData
    /// Newest first.
    let sessions: [BodyMeasurement]
    let onDone: () -> Void

    @State private var fields: [BodySite: String]
    @State private var tried = false
    /// The earlier session being corrected; nil measures today.
    private let correcting: BodyMeasurement?
    private let today: Day
    private let length: Preferences.LengthUnit

    init(data: ScreenData, sessions: [BodyMeasurement], correcting: BodyMeasurement? = nil, onDone: @escaping () -> Void) {
        self.data = data
        self.correcting = correcting
        let today = correcting?.day ?? Day(.now)
        self.today = today
        self.sessions = sessions
        self.onDone = onDone
        let length = data.preferences.length
        self.length = length
        let todays = correcting ?? sessions.first { $0.day == today }
        _fields = State(initialValue: Dictionary(uniqueKeysWithValues: BodySite.allCases.map { site in
            (site, todays?[site].map { Self.shown($0, length) } ?? "")
        }))
    }

    var body: some View {
        Form {
            // Above the fields, where the keyboard can't cover it.
            if let message = problem ?? data.error {
                Text(message).font(Theme.font(14)).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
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
                Text(footer).foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)
        }
        .flowPage()
        .keepsTyping(fields)
        .navigationTitle(correcting == nil ? "Measurements" : "Correct measurements")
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

    private var todays: BodyMeasurement? { correcting ?? sessions.first { $0.day == today } }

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
        let last = sessions.first { $0.day < today }.map { " (\(Format.shortDate($0.day)))" } ?? ""
        return "Grey shows last time\(last). Leave a site blank to skip it; only typed sites are saved."
    }

    private func save() {
        tried = true
        guard problem == nil else { return }
        let session = BodyMeasurement(id: todays?.id ?? UUID(), day: today, recordedAt: correcting?.recordedAt ?? .now, inches: typed)
        if data.save(session) { onDone() }
    }
}
