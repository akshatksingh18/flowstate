import SwiftUI
import UIKit

@main
struct FlowStateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let probe = HealthProbe.shared

    var body: some Scene {
        WindowGroup {
            ProbeView(probe: probe)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await probe.refresh() } }
        }
    }
}

/// HealthKit background delivery can launch the app with no scene, so the observer query is
/// started here, at every launch, rather than from a view.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Unit tests host the app in an unsigned simulator build, which has no HealthKit entitlement.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return true }
        ProbeLog.markFirstLaunch()
        HealthProbe.shared.startBackgroundObserver()
        return true
    }
}

extension Bundle {
    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }
}
