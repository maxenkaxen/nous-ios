import Foundation
import Observation

/// Skriver ut svaret i jämn takt, även när servern skickar det i stora bitar.
@MainActor @Observable
final class Quill {
    /// Chatten där pennan är i gång. Nil när allt är utskrivet.
    private(set) var chat: String?
    /// Hur många tecken som syns.
    private(set) var count = 0
    @ObservationIgnored private var exact = 0.0

    /// En ny fråga, eller ett svar man kommer tillbaka till: det som redan har skrivits skrivs inte om.
    func start(_ chat: String, from count: Int = 0) { (self.chat, self.count, exact) = (chat, count, Double(count)) }
    func stop() { chat = nil }

    /// Den del av svaret som syns nu, eller hela om pennan inte är i gång i den chatten.
    func written(_ text: String, in chat: String) -> String { self.chat == chat ? Block.partial(String(text.prefix(count))) : text }

    /// Ett steg framåt. Sant när allt är utskrivet.
    func write(total: Int, seconds: Double) -> Bool {
        exact = Self.next(exact, total: total, seconds: seconds)
        if Int(exact) != count { count = Int(exact) }
        return count >= total
    }

    /// Lugn takt när pennan är i kapp, snabbare när den ligger efter, men aldrig så fort att det ser ut som ett hopp.
    nonisolated static func next(_ at: Double, total: Int, seconds: Double) -> Double {
        let left = Double(total) - at
        return left <= 0 ? Double(total) : min(Double(total), at + min(700, max(60, left * 1.5)) * min(0.1, seconds))
    }
}
