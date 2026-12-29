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
}
