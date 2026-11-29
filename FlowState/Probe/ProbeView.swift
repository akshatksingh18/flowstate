import SwiftUI

/// The phase 1 diagnostic screen: a plain list of what signing granted and what Apple Health
/// returned. Not product UI; the real screens wait for the phase 3 mockups.
struct ProbeView: View {
    let probe: HealthProbe
    private let profile = ProvisioningProfile.installed()

    var body: some View {
        NavigationStack {
            List {
                signing
                access
                values
                writing
                background
            }
            .navigationTitle("FlowState probe")
            .refreshable { await probe.refresh() }
        }
    }

    private var signing: some View {
        Section("Signing") {
            if let profile {
                LabeledContent("HealthKit granted", value: profile.healthKit ? "Yes" : "No")
                LabeledContent("Background delivery granted", value: profile.healthKitBackgroundDelivery ? "Yes" : "No")
                LabeledContent("Profile expires", value: expiryText(profile))
                Text(profile.entitlementKeys.joined(separator: "\n"))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            } else {
                Text("No provisioning profile: simulator or unsigned build")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("Build", value: Bundle.main.versionString)
        }
    }

    private var access: some View {
        Section("Apple Health access") {
            Text(probe.authorization)
            Button("Request Health access") { Task { await probe.requestAccess() } }
                .disabled(probe.isBusy || !probe.isAvailable)
        }
    }

    private var values: some View {
        Section("Latest values") {
            if probe.rows.isEmpty {
                Text("Nothing read yet").foregroundStyle(.secondary)
            }
            ForEach(probe.rows) { row in
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent(row.title, value: row.value)
                    Text(row.detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Button("Refresh") { Task { await probe.refresh() } }
                .disabled(probe.isBusy)
        }
    }

    private var writing: some View {
        Section("Write test") {
            Text(probe.writeResult)
            Button("Write, read back and delete a test weight") { Task { await probe.writeTestWeight() } }
                .disabled(probe.isBusy)
        }
    }

    private var background: some View {
        Section("Background delivery") {
            Text(probe.backgroundResult)
            LabeledContent("Background wakes", value: "\(probe.backgroundWakes)")
            LabeledContent("Last wake", value: dateText(probe.lastBackgroundWake))
            LabeledContent("First launch", value: dateText(ProbeLog.firstLaunch()))
        }
    }

    private func expiryText(_ profile: ProvisioningProfile) -> String {
        guard let expiry = profile.expiry, let days = profile.daysLeft(now: .now) else { return "Unknown" }
        return "\(expiry.formatted(date: .abbreviated, time: .shortened)) (\(days) days)"
    }

    private func dateText(_ date: Date?) -> String {
        date?.formatted(date: .abbreviated, time: .shortened) ?? "Never"
    }
}
