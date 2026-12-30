import ActivityKit
import Foundation

/// Det som låsskärmen och Dynamic Island visar medan Hugin eller en bot jobbar.
struct HuginActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var doing: String
        var answer: String?
        var needs = false
    }

    let chat: String
    let title: String
    /// Fågeln som jobbar, till exempel skata, och dess färg.
    let figure: String
    let color: String
    let since: Date

    var link: URL? { URL(string: "nous://chatt/" + chat) }
}
