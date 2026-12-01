import SwiftData
import SwiftUI
import UIKit

@main
struct FlowStateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let probe = HealthProbe.shared
    private let sync = HealthSync.shared
    @State private var data = ScreenData(container: AppStore.container, storeError: AppStore.error)

    init() {
        Theme.applyNavigationBar()
    }

    var body: some Scene {
        WindowGroup {
            RootView(sync: sync, data: data)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, !DemoMode.isOn else { return }
            Task {
                await sync.sync(reason: "app opened")
                await HealthWriteBack.shared.flush()
                await probe.refresh()
                await ReminderAlerts.schedule()
            }
        }
    }
}

/// The one store for the app. Built before any scene, because HealthKit background delivery can
/// launch the app with no scene at all.
@MainActor
enum AppStore {
    static let result = Result { try DemoMode.isOn ? DemoData.makeContainer(now: DemoMode.now) : Persistence.makeContainer() }
    static var container: ModelContainer? { try? result.get() }
    static var error: String? {
        if case .failure(let error) = result { return error.localizedDescription }
        return nil
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Unit tests host the app in an unsigned simulator build, which has no HealthKit entitlement.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return true }
        if DemoMode.isOn {
            if let container = AppStore.container { HealthSync.shared.startDemo(container: container, profile: DemoMode.profile) }
            return true
        }
        ProbeLog.markFirstLaunch()
        RestAlerts.shared.install()
        if let container = AppStore.container {
            HealthSync.shared.start(container: container)
            HealthWriteBack.shared.start(container: container)
        }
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
