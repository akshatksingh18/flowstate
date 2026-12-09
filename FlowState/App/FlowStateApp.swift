import SwiftData
import SwiftUI
import UIKit

@main
struct FlowStateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let probe = HealthProbe.shared
    private let sync = HealthSync.shared
    private let data = ScreenData.shared
    private let lock = AppLock.shared

    init() {
        Theme.applyNavigationBar()
    }

    var body: some Scene {
        WindowGroup {
            RootView(sync: sync, data: data)
                .overlay {
                    // Also in the app switcher while the lock is on.
                    if lock.isLocked || (lock.isOn && scenePhase != .active) { LockCover(lock: lock) }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard !DemoMode.isOn else { return }
            if phase == .background { lock.left() }
            if phase == .active {
                if lock.returned() { Task { await lock.unlock() } }
            }
            if phase == .background {
                QuickActionItems.refresh(data)
                // Siri's phrases name your own tags as they are now.
                FlowShortcuts.updateAppShortcutParameters()
            }
            guard phase == .active else { return }
            Task {
                await sync.sync(reason: "app opened")
                await HealthWriteBack.shared.flush()
                await probe.refresh()
                await AutoBackup.shared.run(AppStore.container)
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

extension ScreenData {
    /// The screens' and the shortcuts' one copy.
    static let shared = ScreenData(container: AppStore.container, storeError: AppStore.error)
}

extension AutoBackup {
    static let shared = AutoBackup(state: DemoMode.isOn ? DemoMode.autoBackup : stored(in: .standard))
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
        // Before the first sync, which would make a first install look like an update.
        if let build = Bundle.main.build { WhatsNew.recordLaunch(current: build, hasSynced: SyncState().hasStarted) }
        ProblemReceiver.shared.start()
        RestAlerts.shared.install()
        LogReminders.registerCategories()
        if let container = AppStore.container {
            HealthSync.shared.afterSync = {
                await MorningNoteAlert.check(ScreenData.shared, history: HealthSync.shared.history, profile: HealthSync.shared.profile)
            }
            HealthSync.shared.start(container: container)
            HealthWriteBack.shared.start(container: container)
        }
        return true
    }

    /// A long-press item that launches the app arrives here; later ones go to the scene delegate.
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem { QuickActionItems.open(item) }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

extension Bundle {
    var version: String { object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
    var build: Int? { (object(forInfoDictionaryKey: "CFBundleVersion") as? String).flatMap { Int($0) } }

    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }
}
