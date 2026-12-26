import SwiftUI

/// Settings' plates and steps: which plates you have and how far apart your dumbbells and machine pins
/// are, so suggested loads are ones you can load (`LiftGear`).
struct LiftGearPanel: View {
    let data: ScreenData

    @State private var unit: LoadUnit = .kg

    var body: some View {
        let gear = data.preferences.gear
        let own = Set(gear.sizes(unit))
        Panel("Your weights", footer: "Suggested loads and − and + in a session keep to these. Turn off the plates you don't have.") {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Unit", selection: $unit) {
                    ForEach(LoadUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Plates").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 6)], spacing: 6) {
                    ForEach(LiftGear.plateChoices(unit), id: \.self) { size in
                        plate(size, on: own.contains(size), isLast: own == [size])
                    }
                }
                step("Dumbbells go up by", gear.dumbbells(unit)) { $0.setDumbbells($1, unit) }
                step("Machines go up by", gear.machines(unit)) { $0.setMachines($1, unit) }
            }
        }
        .task {
            if let recent = data.lifts().finished.first?.exercises.first { unit = recent.unit }
        }
    }

    /// The last plate can't be turned off: with none, nothing could be suggested.
    private func plate(_ size: Double, on: Bool, isLast: Bool) -> some View {
        let name = LiftText.load(size)
        return Button {
            data.setPreferences { $0.gear.toggle(size, unit) }
        } label: {
            Text(name).font(Theme.font(15, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(on ? Theme.accent : Theme.track, in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(on ? Theme.page : Theme.text)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLast)
        .accessibilityLabel("\(name) \(unit.rawValue) plate")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func step(_ label: String, _ value: Double, set: @escaping (inout LiftGear, Double) -> Void) -> some View {
        ChoiceRow(label: label, value: "\(LiftText.load(value)) \(unit.rawValue)",
                  options: LiftGear.stepChoices(unit).map { ($0, "\(LiftText.load($0)) \(unit.rawValue)") },
                  selection: value) { choice in data.setPreferences { set(&$0.gear, choice) } }
    }
}
