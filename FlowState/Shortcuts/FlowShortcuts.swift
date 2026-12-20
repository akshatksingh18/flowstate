import AppIntents

/// The app's shortcuts for Siri, Spotlight, the Shortcuts app and the Action button.
struct FlowShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TakeMomentIntent(), phrases: [
            "Take a moment in \(.applicationName)"
        ], shortTitle: "Take a moment", systemImageName: "leaf")
        AppShortcut(intent: LogUsualMealIntent(), phrases: [
            "Log my usual meal in \(.applicationName)",
            "Log my usual in \(.applicationName)"
        ], shortTitle: "Log my usual meal", systemImageName: "fork.knife")
        AppShortcut(intent: LogFoodIntent(), phrases: [
            "Log food in \(.applicationName)",
            "Log a meal in \(.applicationName)"
        ], shortTitle: "Log food", systemImageName: "text.bubble")
        AppShortcut(intent: LogWeightIntent(), phrases: [
            "Log my weight in \(.applicationName)",
            "Add my weight in \(.applicationName)"
        ], shortTitle: "Log my weight", systemImageName: "scalemass")
        AppShortcut(intent: HowAmIIntent(), phrases: [
            "How am I today in \(.applicationName)",
            "How am I doing in \(.applicationName)"
        ], shortTitle: "How am I today", systemImageName: "heart")
        AppShortcut(intent: StartSessionIntent(), phrases: [
            "Start my session in \(.applicationName)",
            "Start my workout in \(.applicationName)"
        ], shortTitle: "Start my session", systemImageName: "dumbbell")
        AppShortcut(intent: TagLastNightIntent(), phrases: [
            "Tag last night \(\.$tag) in \(.applicationName)",
            "Tag last night in \(.applicationName)"
        ], shortTitle: "Tag last night", systemImageName: "tag")
    }
}
