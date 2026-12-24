import SwiftUI

/// Food's water: the day's total with other apps' water from Health, and two buttons that each add a
/// glass with Undo. A tap on the total lists the day's drinks to delete one. No target.
struct WaterPanel: View {
    let data: ScreenData
    let day: Day
    let units: Units
    @Binding var toast: UndoToast?

    @State private var drinks: [WaterDrink] = []
    @State private var others: OtherWater?
    @State private var listing = false

    private var water: WaterDay { WaterDay(drinks: drinks, others: others?.millilitres(on: day)) }

    var body: some View {
        Panel("Water", trailing: "in Apple Health", footer: others?.problem(on: day) ?? WaterWords.footer) {
            SideBySide(spacing: 12) {
                Button { listing = !drinks.isEmpty } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(WaterWords.amount(water.total, units.distance)).font(Theme.number(22, weight: .bold))
                        Text(WaterWords.detail(water, units.distance)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Lists the drinks added, to delete one")
                SideGap()
                HStack(spacing: 8) {
                    ForEach(WaterAmounts.buttons(units.distance), id: \.self) { millilitres in
                        Button { add(millilitres) } label: {
                            Text("+" + WaterWords.amount(millilitres, units.distance))
                                .font(Theme.number(15, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .background(Theme.accent.opacity(0.18), in: Capsule())
                        }
                            .buttonStyle(TapArea())
                            .foregroundStyle(Theme.text)
                            .accessibilityLabel("Add \(WaterWords.amount(millilitres, units.distance)) of water")
                    }
                }
            }
        }
        .task(id: "\(day.key) \(data.revision)") { drinks = data.water(on: day) }
        .task(id: day) { await readOthers() }
        .sheet(isPresented: $listing) { list }
    }

    private func add(_ millilitres: Double) {
        guard let undo = data.addWater(millilitres, on: day) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: "Added \(WaterWords.amount(millilitres, units.distance)) of water", undo: undo)
    }

    private func readOthers() async {
        guard !DemoMode.isOn else { return }
        others = await OtherWater.read(on: day) { try await HealthReader.otherWater(on: $0) }
    }

    private var list: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(drinks.reversed(), id: \.id) { drink in
                        RowView(item: RowItem(Format.clock(drink.drankAt), value: WaterWords.amount(drink.millilitres, units.distance)))
                            .listRowInsets(RowView.listInsets)
                    }
                    .onDelete { offsets in
                        let shown = Array(drinks.reversed())
                        for index in offsets { data.deleteWater(shown[index].id) }
                    }
                } footer: {
                    Text("Swipe a drink to delete it.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }
            .onChange(of: drinks.isEmpty) { _, empty in if empty { listing = false } }
            .flowPage()
            .navigationTitle("Water added")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { listing = false } }
            }
        }
    }
}

/// Water other apps logged in Health for one day, or why it couldn't be read. It belongs to that day
/// only, so another day's total, or a failed read, never leaves an old amount on screen. Pure.
struct OtherWater: Equatable {
    let day: Day
    /// ml; nil when none was logged or the read failed.
    let millilitres: Double?
    let problem: String?

    static func read(on day: Day, _ load: @Sendable (Day) async throws -> Double?) async -> OtherWater {
        do {
            return OtherWater(day: day, millilitres: try await load(day), problem: nil)
        } catch {
            return OtherWater(day: day, millilitres: nil,
                              problem: "Water from other apps couldn't be read from Health: \(HealthProblem.words(error))")
        }
    }

    /// The amount when it was read for `shown`.
    func millilitres(on shown: Day) -> Double? { shown == day ? millilitres : nil }

    func problem(on shown: Day) -> String? { shown == day ? problem : nil }
}

/// Water's words: ml and L with km, fl oz with mi, as the distance unit reads. Pure.
enum WaterWords {
    static let footer = "Written to Apple Health as water, with water other apps logged there. No daily target: "
        + "what people need varies with size, activity and heat, and food brings water too."

    /// "250 ml", "1.25 L", "1.5 L", "8 fl oz".
    static func amount(_ millilitres: Double, _ distance: Preferences.DistanceUnit, locale: Locale = .current) -> String {
        if distance == .mi { return "\(Format.number(millilitres / WaterAmounts.millilitresPerFluidOunce, locale: locale))\u{00A0}fl oz" }
        guard millilitres >= 1_000 else { return "\(Format.number(millilitres, locale: locale))\u{00A0}ml" }
        let digits = (millilitres / 10).rounded().truncatingRemainder(dividingBy: 10) == 0 ? 1 : 2
        return "\(Format.number(millilitres / 1_000, digits: digits, locale: locale))\u{00A0}L"
    }

    /// "4 added · last 14:20 · 300 ml from other apps", or "None added yet".
    static func detail(_ water: WaterDay, _ distance: Preferences.DistanceUnit, calendar: Calendar = .current, locale: Locale = .current) -> String {
        var parts = [String]()
        if let last = water.last {
            parts.append("\(water.drinks.count) added · last \(Format.clock(last, calendar: calendar))")
        } else {
            parts.append("None added yet")
        }
        if let others = water.others, others > 0 { parts.append("\(amount(others, distance, locale: locale)) from other apps") }
        return parts.joined(separator: " · ")
    }
}
