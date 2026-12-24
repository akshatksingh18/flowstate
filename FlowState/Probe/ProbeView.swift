import SwiftUI

/// The diagnostic screen: what signing granted, what Apple Health returned and what the sync
/// stored. Opened from Settings; not product UI.
struct ProbeView: View {
    let probe: HealthProbe
    let sync: HealthSync
    let storeError: String?
    @Environment(\.dismiss) private var dismiss
    private let planned = PlannedWorkoutProbe.shared
    private let profile = ProvisioningProfile.installed()

    var body: some View {
        NavigationStack {
            List {
                Group {
                    signing
                    access
                    values
                    writing
                    plannedWorkouts
                    syncing
                    RMSSDComparisonSection(history: sync.history)
                    daily
                }
                .listRowBackground(Theme.surface)
            }
            .flowPage()
            .navigationTitle("Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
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

    private var plannedWorkouts: some View {
        Section("Planned workouts") {
            LabeledContent("Watch scheduling", value: planned.support)
            LabeledContent("Permission", value: planned.authorization)
            LabeledContent("Schedule", value: planned.scheduling)
            LabeledContent("Read back", value: planned.readBack)
            LabeledContent("Remove", value: planned.removal)
            Button("Ask, schedule tomorrow 07:00 and read back") { Task { await planned.run() } }
                .disabled(planned.isBusy)
            Button("Read back again") { Task { await planned.read() } }
                .disabled(planned.isBusy)
            if !planned.found.isEmpty {
                Button("Remove the FlowState test", role: .destructive) { Task { await planned.removeTests() } }
                    .disabled(planned.isBusy)
            }
        }
        .task { await planned.readPermission() }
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
        let history = ScoreHistory(sync.history)
        return Section("Daily inputs and scores, last 7 stored days") {
            Text(Self.profileText(sync.profile)).font(.caption.monospaced())
            if sync.history.isEmpty {
                Text("No stored days yet").foregroundStyle(.secondary)
            }
            ForEach(sync.history.prefix(7), id: \.day) { inputs in
                VStack(alignment: .leading, spacing: 2) {
                    Text(inputs.day.key).font(.headline)
                    Text(Self.summary(inputs)).font(.caption.monospaced()).foregroundStyle(.secondary)
                    Text(Self.scores(inputs.day, history, sync.profile)).font(.caption.monospaced())
                }
            }
        }
    }

    private static func profileText(_ profile: Profile) -> String {
        let birthday = profile.birthday.map { "born \($0.key)" } ?? "no date of birth"
        let height = profile.heightCentimeters.map { String(format: "%.0f cm", $0) } ?? "no height"
        return "Profile: \(birthday), \(profile.sex?.rawValue ?? "no sex"), \(height)"
    }

    /// Each score, or what it is waiting for.
    private static func scores(_ day: Day, _ history: ScoreHistory, _ profile: Profile) -> String {
        func line<Value: Equatable>(_ name: String, _ outcome: ScoreOutcome<Value>, _ text: (Value) -> String) -> String {
            switch outcome {
            case .ready(let value): return "\(name) \(text(value))"
            case .waiting(let reason): return "\(name): \(reason.text)"
            }
        }
        return [
            line("Recovery", Recovery.compute(day, history: history)) {
                "\(String(format: "%.0f", $0.score)), \($0.band.rawValue)"
            },
            line("Strain", Strain.compute(day, history: history, profile: profile)) {
                "\(String(format: "%.1f", $0.strain)) from \($0.measuredMinutes) min, \($0.workoutMinutes) in workouts"
            },
            line("Sleep", SleepScore.compute(day, history: history, profile: profile)) {
                String(format: "%.0f, need %.1f h", $0.score, $0.need.need / 3_600)
            },
        ].joined(separator: "\n")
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
            "Distance \(value(inputs.walkingRunningDistance.map { $0 / 1_000 }, "%.2f")) km, waking HR minutes \(inputs.wakingHeartRate.count)",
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
