import Foundation

enum ServiceError: Error, Equatable {
    /// Nätet eller servern svarar inte. Värt att försöka igen.
    case lost
    /// Nyckeln gäller inte längre, så appen måste parkopplas igen.
    case unpaired
    /// Servern sa nej, med en förklaring som går att visa.
    case refused(String)
}

/// Tjänsten på servern, eller demot.
protocol Service: Sendable {
    func overview() async throws -> Overview
    func messages(_ chat: String) async throws -> [Message]
    /// Strömmen slutar med .done eller .failed. Samma fråga skickad igen hakar på samma svar, efter `ask.after`.
    func ask(_ ask: Ask) -> AsyncThrowingStream<Numbered, Error>
    func stop(_ ask: String) async throws
    func delete(_ chat: String) async throws
    func rename(_ chat: String, _ title: String) async throws
    func choose(_ brain: String) async throws
    /// Bilden som JPEG.
    func photo(_ id: String) async throws -> Data
    func search(_ text: String) async throws -> [Hit]
    /// Chatten är läst, så notisen om den behövs inte.
    func read(_ chat: String) async throws

    // Bottarna
    func bot(_ id: String) async throws -> BotDetail
    /// Ett förslag på en bot efter en beskrivning, eller en ändring av det förra förslaget.
    func suggest(_ text: String, earlier: BotDraft?) async throws -> BotDraft
    /// Skapar eller ändrar.
    func save(_ id: String, _ draft: BotDraft) async throws
    func turn(_ id: String, on: Bool) async throws
    func run(_ id: String) async throws
    func deleteBot(_ id: String) async throws
    func forget(_ memory: Int) async throws
    /// Låter boten drömma nu.
    func dream(_ id: String) async throws
    /// Tar bort något inplanerat.
    func cancel(_ plan: Int) async throws
}
