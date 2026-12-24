import SwiftUI

struct SettingsDayPicker: View {
    let data: ScreenData
    var body: some View {
        let today = Day(.now)
        let style = data.preferences.style(on: today)
        ChoiceRow(label: "Day type", sub: "For today", value: style.rawValue,
                  options: Preferences.DayStyle.allCases.map { ($0, $0.rawValue) }, selection: style) { choice in
            data.setPreferences { $0.choose(choice, on: today) }
        }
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
