import AppIntents
import Foundation

/// Tags the night that ended this morning, as Today's Last night card does: "Tag last night Alcohol
/// in FlowState". Alcohol asks how many drinks. A tag already on stays on; Siri never takes one off.
struct TagLastNightIntent: AppIntent {
    static let title: LocalizedStringResource = "Tag last night"
    static let description = IntentDescription("Tags the night that ended this morning, as on Today's Last night card.")

    @Parameter(title: "Tag", requestValueDialog: "Which tag?") var tag: NightTagEntity
    @Parameter(title: "Drinks", requestValueDialog: "How many drinks?") var drinks: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Tag last night \(\.$tag)") { \.$drinks }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let name = tag.id
        let count = name == TagName.alcohol ? drinks : nil
        if name == TagName.alcohol {
            guard let count else { throw $drinks.needsValueError("How many drinks?") }
            guard (1...TagName.maximumDrinks).contains(count) else {
                throw $drinks.needsValueError("How many drinks, 1 to \(TagName.maximumDrinks)?")
            }
        }
        let data = ScreenData.shared
        var change = NightTags.Change.already
        guard data.changeTags(on: Day(.now), { change = $0.turnOn(name, drinks: count) }) != nil else {
            throw ShortcutFailure(text: data.error ?? "The tag couldn't be saved.")
        }
        return .result(dialog: "\(ShortcutWords.tagged(name, drinks: count, change))")
    }
}

/// A tag Siri can name: Alcohol, Travel, Stress and your own from the card.
struct NightTagEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tag"
    static let defaultQuery = NightTagQuery()

    /// The tag's name.
    let id: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

/// The tags on the card now; a tag taken off the card is no longer offered.
struct NightTagQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [NightTagEntity] {
        let names = Self.names()
        return identifiers.filter(names.contains).map(NightTagEntity.init(id:))
    }

    @MainActor
    func entities(matching string: String) async throws -> [NightTagEntity] {
        Self.names().filter { $0.localizedCaseInsensitiveContains(string) }.map(NightTagEntity.init(id:))
    }

    @MainActor
    func suggestedEntities() async throws -> [NightTagEntity] {
        Self.names().map(NightTagEntity.init(id:))
    }

    @MainActor
    private static func names() -> [String] {
        TagName.tappable(own: ScreenData.shared.preferences.ownTags ?? [])
    }
}
