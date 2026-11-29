import SwiftUI

/// The diagnostic screen: what signing granted, what Apple Health returned and what the sync
/// stored. Not product UI; the real screens wait for the phase 3 mockups.
struct ProbeView: View {
    let probe: HealthProbe
    let sync: HealthSync
    let storeError: String?
    private let profile = ProvisioningProfile.installed()

    var body: some View {
        NavigationStack {
            List {
                signing
                access
                values
                writing
                syncing
                daily
            }
            .navigationTitle("FlowState probe")
            .refreshable {
                await sync.sync(reason: "pulled to refresh")
                await probe.refresh()
            }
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

    private var syncing: some View {
        Section("Sync and background delivery") {
            if let storeError {
                Text("Store failed to open: \(storeError)").foregroundStyle(.red)
            }
            LabeledContent("Status", value: sync.isSyncing ? "Syncing…" : sync.status)
            LabeledContent("Background delivery", value: sync.backgroundDelivery)
            LabeledContent("Last sync", value: dateText(sync.lastSync))
            LabeledContent("Background wakes", value: "\(probe.backgroundWakes)")
            LabeledContent("Last wake", value: dateText(probe.lastBackgroundWake))
            LabeledContent("First launch", value: dateText(ProbeLog.firstLaunch()))
            LabeledContent("Health write-back", value: HealthWriteBack.shared.status)
            Button("Sync now") { Task { await sync.sync(reason: "button") } }
                .disabled(sync.isSyncing)
        }
    }

    private var daily: some View {
        Section("Daily inputs, last 7 stored days") {
            if sync.recent.isEmpty {
                Text("No stored days yet").foregroundStyle(.secondary)
            }
            ForEach(sync.recent, id: \.day) { inputs in
                VStack(alignment: .leading, spacing: 2) {
                    Text(inputs.day.key).font(.headline)
                    Text(Self.summary(inputs)).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// One line per measurement; a dash means Health had nothing for it.
    private static func summary(_ inputs: DailyInputs) -> String {
        func value(_ number: Double?, _ format: String) -> String {
            number.map { String(format: format, $0) } ?? "–"
        }
        let sleep = inputs.sleep.map {
            "\(value($0.asleepSeconds / 3_600, "%.1f")) h\($0.fromWatch ? "" : " (not Watch)")"
        } ?? "–"
        return [
            "Sleep \(sleep), naps \(inputs.napCount)",
            "RMSSD \(value(inputs.overnightRMSSD, "%.0f")) ms from \(inputs.rmssdSeriesCount) series, SDNN \(value(inputs.overnightSDNN, "%.0f")) ms",
            "RHR \(value(inputs.restingHeartRate, "%.0f")), sleeping HR \(value(inputs.sleepingHeartRate, "%.0f")), resp \(value(inputs.respiratoryRate, "%.1f"))",
            "Wrist temp \(value(inputs.wristTemperature, "%.2f")) °C, SpO2 \(value(inputs.oxygenSaturation, "%.0f")) %",
            "Steps \(value(inputs.steps, "%.0f")), active \(value(inputs.activeEnergy, "%.0f")) kcal, exercise \(value(inputs.exerciseMinutes, "%.0f")) min",
            "HR samples \(inputs.heartRateSampleCount), mean \(value(inputs.meanHeartRate, "%.0f")), max \(value(inputs.maxHeartRate, "%.0f")), workouts \(inputs.workouts.count)",
        ].joined(separator: "\n")
    }

    private func expiryText(_ profile: ProvisioningProfile) -> String {
        guard let expiry = profile.expiry, let days = profile.daysLeft(now: .now) else { return "Unknown" }
        return "\(expiry.formatted(date: .abbreviated, time: .shortened)) (\(days) days)"
    }

    private func dateText(_ date: Date?) -> String {
        date?.formatted(date: .abbreviated, time: .shortened) ?? "Never"
    }
}
