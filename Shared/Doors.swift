import AppIntents

/// Vägarna rakt in i appen. Ikonens meny, låsskärmen, kontrollerna, widgetarna och Siri öppnar samma dörrar,
/// och som länkar heter de nous://ny, nous://prata och nous://bottar.
enum Door: String, CaseIterable, AppEnum {
    case ny, prata, bottar

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Del av Hugin"
    static let caseDisplayRepresentations: [Door: DisplayRepresentation] = [.ny: "Ny fråga", .prata: "Prata", .bottar: "Bottar"]

    /// Appen säger vad som händer när en dörr öppnas.
    @MainActor static var enter: @MainActor (Door) -> Void = { _ in }

    var link: URL { URL(string: "nous://" + rawValue)! }
}

/// Öppnar appen på rätt ställe. Kontrollerna kräver att den finns både i appen och i tillägget, men den körs alltid i appen.
struct OpenDoor: OpenIntent {
    static let title: LocalizedStringResource = "Öppna i Hugin"

    @Parameter(title: "Del") var target: Door

    init() {}
    init(_ target: Door) { self.target = target }

    @MainActor func perform() async throws -> some IntentResult {
        Door.enter(target)
        return .result()
    }
}
