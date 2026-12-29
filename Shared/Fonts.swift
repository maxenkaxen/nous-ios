import SwiftUI

/// Typsnitten. All text i appen är skriven för hand, också koden. Storlekarna följer telefonens textstorlek.
extension Font {
    enum Ink: Double {
        case tiny = 17, small = 19, label = 21, note = 21.5, body = 23, title = 25

        fileprivate var style: Font.TextStyle {
            switch self {
            case .tiny: .caption
            case .small: .footnote
            case .label: .subheadline
            case .note: .callout
            case .body: .body
            case .title: .headline
            }
        }
    }

    /// Handstilen är smal och låg, så talen är större än i systemets typsnitt men texten upplevs lika stor.
    static func ink(_ ink: Ink) -> Font { .custom(ink == .title ? "Caveat-Bold" : "Caveat-Regular", size: ink.rawValue, relativeTo: ink.style) }
    static let inkCode = Font.custom("MonaspaceRadon-Regular", size: 14.5, relativeTo: .subheadline)
}
