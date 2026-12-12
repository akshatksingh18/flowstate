import ActivityKit
import SwiftUI
import WidgetKit

/// What the signature granted, the shared write the widget reads, and a test Live Activity.
struct CheckView: View {
    @State private var signing = ""
    @State private var shared = ""
    @State private var activity = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Signing") {
                    LabeledContent("Bundle ID", value: Bundle.main.bundleIdentifier ?? "none")
                    Text(signing)
                }
                Section {
                    Text(shared)
                    Button("Write again and reload the widget", action: writeShared)
                } header: {
                    Text("Shared with the widget")
                } footer: {
                    Text("The widget's third line shows the time written here, or why it can't.")
                }
                Section {
                    Button("Start a 2-minute rest timer", action: startTimer)
                    Button("End it", role: .destructive, action: endTimer)
                    Text(activity)
                } header: {
                    Text("Live Activity")
                } footer: {
                    Text("Lock the phone: the timer counts down on the lock screen and in the Dynamic Island.")
                }
            }
            .navigationTitle("Widget check")
        }
        .onAppear {
            readSigning()
            writeShared()
            describeActivities()
        }
    }

    private func readSigning() {
        do {
            if let granted = try SharedGroup.grantedForThisBundle() {
                signing = granted.isEmpty
                    ? "The profile grants no App Group."
                    : "App Groups granted: " + granted.joined(separator: ", ")
            } else {
                signing = "No embedded profile (not signed by a signer)."
            }
        } catch {
            signing = "Profile error: \(error)"
        }
    }

    private func writeShared() {
        let now = Date.now
        switch SharedGroup.sharedFile() {
        case .success(let url):
            do {
                try now.ISO8601Format().write(to: url, atomically: true, encoding: .utf8)
                shared = "Wrote \(now.formatted(date: .omitted, time: .standard)) to \(url.deletingLastPathComponent().lastPathComponent)."
            } catch {
                shared = "Write failed: \(error.localizedDescription)"
            }
        case .failure(let reason):
            shared = "No shared container: \(reason)"
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func startTimer() {
        let start = Date.now
        let state = RestTimerAttributes.ContentState(started: start, ends: start.addingTimeInterval(120))
        do {
            _ = try Activity.request(
                attributes: RestTimerAttributes(label: "Rest"),
                content: ActivityContent(state: state, staleDate: state.ends),
                pushType: nil)
            describeActivities()
        } catch {
            activity = "Start failed: \(error.localizedDescription)"
        }
    }

    private func endTimer() {
        Task {
            for running in Activity<RestTimerAttributes>.activities {
                await running.end(nil, dismissalPolicy: .immediate)
            }
            describeActivities()
        }
    }

    private func describeActivities() {
        let enabled = ActivityAuthorizationInfo().areActivitiesEnabled
        let running = Activity<RestTimerAttributes>.activities.count
        activity = "Live Activities allowed: \(enabled ? "yes" : "no"). Running: \(running)."
    }
}
