import Foundation
import MetricKit

/// Takes the crash and freeze reports Apple's MetricKit hands FlowState after a launch and keeps them
/// in `ProblemLog`. Nothing is sent anywhere. A crash takes the tab that was on screen when the app
/// last stopped.
final class ProblemReceiver: NSObject, MXMetricManagerSubscriber {
    static let shared = ProblemReceiver()

    /// Read once at launch, before this launch shows a tab.
    private var screenAtLaunch: String?
    private(set) var failure: String?

    func start() {
        screenAtLaunch = ProblemLog.lastScreen()
        MXMetricManager.shared.add(self)
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let screen = screenAtLaunch
        let reports = payloads.flatMap { payload -> [(ProblemReport, Data)] in
            let crashes = (payload.crashDiagnostics ?? []).map { crash in
                (ProblemReport(id: UUID(), kind: .crash, at: payload.timeStampEnd, build: crash.metaData.applicationBuildVersion,
                               tab: screen, exception: crash.exceptionType?.intValue, signal: crash.signal?.intValue,
                               reason: crash.terminationReason, hangSeconds: nil), crash.jsonRepresentation())
            }
            let hangs = (payload.hangDiagnostics ?? []).map { hang in
                (ProblemReport(id: UUID(), kind: .hang, at: payload.timeStampEnd, build: hang.metaData.applicationBuildVersion,
                               tab: nil, exception: nil, signal: nil, reason: nil,
                               hangSeconds: hang.hangDuration.converted(to: .seconds).value), hang.jsonRepresentation())
            }
            return crashes + hangs
        }
        do {
            try ProblemLog.standard().save(reports)
        } catch {
            failure = "Problem reports couldn't be saved: \(error.localizedDescription)"
        }
    }
}
