import SwiftUI

struct SettingsDayPicker: View {
    let data: ScreenData
    var body: some View {
        let today = Day(.now)
        LabeledContent("Day type") {
            Picker("Day type", selection: Binding(get: { data.preferences.style(on: today) }, set: { style in
                data.setPreferences { $0.choose(style, on: today) }
            })) {
                ForEach(Preferences.DayStyle.allCases, id: \.self) { style in Text(style.rawValue).tag(style) }
            }.pickerStyle(.menu).labelsHidden()
        }.frame(minHeight: 44)
    }
}

struct DayStyleMenu: View {
    let data: ScreenData
    @Binding var showDates: Bool

    var body: some View {
        let today = Day(.now)
        let current = data.preferences.style(on: today)
        Menu {
            Picker("Today", selection: Binding(get: { current }, set: { style in
                data.setPreferences { $0.choose(style, on: today) }
            })) {
                ForEach(Preferences.DayStyle.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            Button(showDates ? "Hide this week" : "Show this week", systemImage: "calendar") { showDates.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text(current == .normal ? "Day" : current.rawValue)
                Image(systemName: "chevron.down").font(.caption)
            }.font(.subheadline).frame(minHeight: 44)
        }.accessibilityLabel("Day type, " + current.rawValue)
    }
}
