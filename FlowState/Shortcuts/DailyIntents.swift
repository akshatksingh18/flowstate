import AppIntents
import Foundation

/// Saves a weigh-in in the unit the app shows; Siri asks for the number.
struct LogWeightIntent: AppIntent {
    static let title: LocalizedStringResource = "Log my weight"
    static let description = IntentDescription("Saves a weigh-in, in the unit FlowState shows.")

    @Parameter(title: "Weight", requestValueDialog: "What weight?") var weight: Double

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$weight)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = ScreenData.shared
        guard !data.preferences.gentle else { throw ShortcutFailure(text: "Weight logging is paused in Gentle mode.") }
        let unit = BodyProgress.displayUnit(data.weighIns(), preferred: data.preferences.massUnit)
        guard (try? BodyLog.kilograms(weight, unit)) != nil else {
            throw $weight.needsValueError("What weight, in \(unit.rawValue)?")
        }
        guard let reading = data.weigh(weight, unit, at: .now) else {
            throw ShortcutFailure(text: data.error ?? "The weigh-in couldn't be saved.")
        }
        QuickActionItems.refresh(data)
        return .result(dialog: "\(BodyModel.weight(reading.kilograms, unit)) \(unit.rawValue) saved")
    }
}

/// Says Today's sentence, with Health read first. Asks to unlock: it is about your body.
struct HowAmIIntent: AppIntent {
    static let title: LocalizedStringResource = "How am I today"
    static let description = IntentDescription("Says the sentence at the top of Today.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await HealthSync.shared.sync(reason: "Siri asked")
        if ScreenData.shared.preferences.gentle { return .result(dialog: "Gentle mode is on. Take today at your own pace.") }
        let model = ScreenData.shared.today(sync: .shared, day: Day(.now), now: .now)
        return .result(dialog: "\(ShortcutWords.today(model.sentence))")
    }
}

struct TakeMomentIntent: AppIntent {
    static let title: LocalizedStringResource = "Take a moment"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        LaunchRequest.shared.asked = .moment
        return .result()
    }
}

/// Opens the app on the running session, or starts the split's next one.
struct StartSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Start my session"
    static let description = IntentDescription("Starts your next lift session, or goes back to the one under way.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        LaunchRequest.shared.asked = .session
        return .result()
    }
}
