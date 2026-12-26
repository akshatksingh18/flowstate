import SwiftUI

enum SettingsGroup: String, CaseIterable, Identifiable {
    case display = "Display and day modes"
    case plan = "Goals and schedule"
    case units = "Units and shortcuts"
    case privacy = "Health and privacy"
    case reminders = "Reminders"
    case backup = "Backup and transfer"
    case status = "App status"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .display: "eye"
        case .plan: "calendar"
        case .units: "slider.horizontal.3"
        case .privacy: "lock"
        case .reminders: "bell"
        case .backup: "externaldrive"
        case .status: "checkmark.circle"
        }
    }

    var tone: Tone {
        switch self {
        case .display: .sleep
        case .plan: .strain
        case .units: .water
        case .privacy: .heart
        case .reminders: .food
        case .backup: .body
        case .status: .recovery
        }
    }

    var terms: String {
        switch self {
        case .display: "gentle quiet focus opening body today busy rest travel show first preview visibility"
        case .plan: "week move lift run training calories macros budget bank sleep target treadmill"
        case .units: "weight kg lb distance miles km length cm measurements pace energy kJ kcal vibration haptics Siri Action button plates dumbbells machine lift steps"
        case .privacy: "face id lock healthkit watch permissions write food weight lift workouts lookup barcode camera"
        case .reminders: "notification alert meals breakfast lunch dinner weigh-in weight morning note"
        case .backup: "restore export import files automatic spreadsheet csv whoop health trends report copy text ai"
        case .status: "sync last backup signing expiry expires profile renew version diagnostics problems crash sleep freshness workouts diary"
        }
    }

    static func matching(_ query: String) -> [Self] {
        allCases.filter { FoodPicker.matches(query, $0.rawValue, $0.terms) || query.trimmingCharacters(in: .whitespaces).isEmpty }
    }
}

struct StatusIntervention: View {
    let sync: HealthSync
    let data: ScreenData
    @State private var signing = ProvisioningProfile.installed()

    var body: some View {
        let days = signing?.daysLeft(now: .now)
        if let issue = SettingsModel.intervention(backupFailed: AutoBackup.shared.state?.failure != nil, signingDays: days) {
            NavigationLink {
                SettingsView(sync: sync, data: data, initialGroup: (days ?? 2) <= 1 ? .status : .backup)
            } label: {
                Label(issue, systemImage: "exclamationmark.circle").font(.subheadline)
            }
        }
    }
}

struct SettingsGroupRow: View {
    let group: SettingsGroup
    let open: Bool
    let warning: String?
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                FamilyIcon(symbol: group.icon, color: Theme.color(group.tone))
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.rawValue)
                    if let warning { Text(warning).font(.caption).foregroundStyle(Theme.yellow) }
                }
                Spacer()
                Image(systemName: open ? "chevron.up" : "chevron.down").font(.caption).foregroundStyle(Theme.text2)
            }.frame(minHeight: 52).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityValue(open ? "Expanded" : "Collapsed")
    }
}
