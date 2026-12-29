import ActivityKit
import Foundation

/// Det som låsskärmen och Dynamic Island visar medan Nous eller en bot jobbar.
struct NousActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var doing: String
        /// Klar eller inte, en per hjälpare.
        var helpers: [Bool] = []
        var answer: String?
        var needs = false
    }

    let chat: String
    let title: String
    /// Boten som jobbar. Nil för en vanlig chatt.
    let animal: Animal?
    let since: Date

    var link: URL? { URL(string: "nous://chatt/" + chat) }
}
