import SwiftUI

/// The lift or treadmill session running now; at most one of each kind can run, and a lift
/// session comes first.
enum LiveSession {
    case lift(LiftWorkout)
    case treadmill(TreadmillSession)

    var id: UUID {
        switch self {
        case .lift(let workout): workout.id
        case .treadmill(let session): session.id
        }
    }

    var title: String {
        switch self {
        case .lift(let workout): workout.splitName ?? "Lift session"
        case .treadmill(let session): session.liveTitle
        }
    }

    var symbol: String {
        switch self {
        case .lift: "dumbbell"
        case .treadmill: "figure.walk.treadmill"
        }
    }

    @MainActor
    static func current(_ data: ScreenData) -> LiveSession? {
        if let active = data.lifts().active { return .lift(active) }
        return data.treadmillSessions().last(where: \.isActive).map(LiveSession.treadmill)
    }
}

/// A running session full screen, over the tabs: its name as the title, the chevron that hides it
/// (it keeps running above the tab bar) and its summary when it finishes. Closes itself once the
/// session has ended and its summary is gone.
struct LiveSessionView: View {
    let sync: HealthSync
    let data: ScreenData
    let live: LiveSession?
    let close: () -> Void

    @State private var lifts = ScreenData.Lifts.empty
    @State private var liftSummary: LiftWorkout?
    @State private var treadmillSummary: TreadmillSession?

    var body: some View {
        NavigationStack {
            Group {
                switch live {
                case .lift(let workout)?:
                    LiftSessionView(data: data, workout: workout, lifts: lifts) { liftSummary = $0 }
                        .dynamicTypeSize(...TextSize.largestInTables)
                case .treadmill(let session)?:
                    TreadmillView(data: data, session: session) { treadmillSummary = $0 }
                case nil:
                    Color.clear
                }
            }
            .listStyle(.insetGrouped)
            .listGutter()
            .flowPage()
            .tint(Theme.train)
            .navigationTitle(live?.title ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: close) { Image(systemName: "chevron.down") }
                        .accessibilityLabel("Hide session")
                        .accessibilityHint("It keeps running above the tab bar")
                }
            }
        }
        .task(id: data.revision) { lifts = data.lifts() }
        .sheet(item: $liftSummary, onDismiss: closeIfOver) { workout in
            LiftSummaryView(data: data, workout: workout, finished: lifts.finished, profile: sync.profile, history: sync.history)
        }
        .sheet(item: $treadmillSummary, onDismiss: closeIfOver) { session in
            TreadmillSummaryView(data: data, session: session,
                                 workouts: sync.history.first { $0.day == Day(session.startedAt) }?.workouts ?? [])
        }
        .onChange(of: live?.id) { closeIfOver() }
    }

    /// Closes once nothing runs and no summary is showing. It asks the log: a sheet's onDismiss can
    /// hold the `live` from before the session ended.
    private func closeIfOver() {
        if LiveSession.current(data) == nil, liftSummary == nil, treadmillSummary == nil { close() }
    }
}
