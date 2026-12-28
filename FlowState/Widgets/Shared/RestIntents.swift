import AppIntents

/// The lock-screen rest timer's buttons. iOS runs a Live Activity's intent in the app, without
/// opening it, so the extension only draws them; the app sets `run` at launch.
enum RestControl {
    enum Action { case more, skip }

    @MainActor static var run: ((Action) async -> Void)?
}

struct MoreRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Rest 15 seconds more"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        await RestControl.run?(.more)
        return .result()
    }
}

struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip the rest"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        await RestControl.run?(.skip)
        return .result()
    }
}
