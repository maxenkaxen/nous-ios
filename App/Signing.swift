import Foundation

/// Bygget på telefonen och hur länge signeringen gäller. Med ett gratis Apple-konto är det sju dagar.
enum Signing {
    static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"

    /// Nil i simulatorn, där appen inte är signerad.
    static let expires: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let data = try? Data(contentsOf: url) else { return nil }
        return date(in: data)
    }()

    /// Profilen är en signerad fil med en vanlig plist inuti.
    static func date(in data: Data) -> Date? {
        guard let first = data.range(of: Data("<?xml".utf8)), let last = data.range(of: Data("</plist>".utf8)), first.lowerBound < last.upperBound else { return nil }
        let plist = try? PropertyListSerialization.propertyList(from: data.subdata(in: first.lowerBound..<last.upperBound), format: nil)
        return (plist as? [String: Any])?["ExpirationDate"] as? Date
    }

    static var text: String? { expires.map { text($0) } }

    static func text(_ date: Date, zone: TimeZone = .current) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide).hour().minute()
        style.locale = Locale(identifier: "sv_SE")
        style.timeZone = zone
        return date.formatted(style)
    }
}
