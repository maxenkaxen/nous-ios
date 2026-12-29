import Foundation

/// En egen liten hjälpreda med ett jobb, ett minne och kanske en tid då den jobbar av sig själv.
struct Bot: Codable, Identifiable, Equatable, Sendable {
    enum State: String, Codable, Sendable {
        case working = "jobbar", asking = "fråga", done = "klar", waiting = "väntar", resting = "vilar"
        /// En nyare server kan ha fler lägen.
        init(from decoder: Decoder) throws { self = State(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .resting }
    }

    var id: String
    var name: String
    var role: String
    var figure: String
    var on: Bool
    /// Rutinen i ord, till exempel "Vardagar 07.30". Tom utan rutin.
    var when: String
    var days: [Int]?
    var time: String?
    var next: Date?
    var state: State
    /// Vad den gör eller sa senast.
    var line: String
    var at: Date

    var animal: Animal { Animal(rawValue: figure) ?? .uggla }

    /// Det som står under namnet i listan.
    func news(now: Date = .now, calendar: Calendar = .current) -> String {
        switch state {
        case .working: return line.isEmpty ? "Jobbar" : line
        case .waiting where next != nil: return "Vaknar " + Routine.soon(next ?? now, now: now, calendar: calendar)
        case .resting where line.isEmpty: return "Skriv när du vill något"
        default: return line.isEmpty ? "Vilar" : line
        }
    }
}

struct Memory: Codable, Identifiable, Equatable, Sendable {
    var id: Int
    var text: String
    var at: Date
}

/// Allt om en bot, för dess egen sida.
struct BotDetail: Decodable, Equatable, Sendable {
    var bot: Bot
    var draft: BotDraft
    var memory: [Memory]

    private enum Key: String, CodingKey { case memory }

    init(bot: Bot, draft: BotDraft, memory: [Memory]) { (self.bot, self.draft, self.memory) = (bot, draft, memory) }

    init(from decoder: Decoder) throws {
        bot = try Bot(from: decoder)
        draft = try BotDraft(from: decoder)
        memory = try decoder.container(keyedBy: Key.self).decodeIfPresent([Memory].self, forKey: .memory) ?? []
    }
}

/// En bot som den beskrivs: ett förslag från servern, eller ändringar på väg dit.
struct BotDraft: Codable, Equatable, Sendable {
    var name: String
    var role: String
    var figure: String
    var job: String
    /// Måndag är 1. Nil betyder ingen rutin.
    var days: [Int]?
    var time: String?
    var remembers: String?
    var asks: String?

    var animal: Animal { Animal(rawValue: figure) ?? .uggla }
    var when: String { Routine.describe(days, time) }

    private enum Key: String, CodingKey { case name, role, figure, job, days, time, remembers, asks }

    init(name: String, role: String, figure: String, job: String, days: [Int]? = nil, time: String? = nil, remembers: String? = nil, asks: String? = nil) {
        (self.name, self.role, self.figure, self.job, self.days, self.time, self.remembers, self.asks) = (name, role, figure, job, days, time, remembers, asks)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(name, forKey: .name)
        try c.encode(role, forKey: .role)
        try c.encode(figure, forKey: .figure)
        try c.encode(job, forKey: .job)
        // Null tar bort rutinen. Saknas fälten låter servern den vara.
        try c.encode(days, forKey: .days)
        try c.encode(time, forKey: .time)
        try c.encodeIfPresent(remembers, forKey: .remembers)
        try c.encodeIfPresent(asks, forKey: .asks)
    }
}

/// Tiderna i ord. Samma ord som servern använder.
enum Routine {
    static let letters = ["M", "T", "O", "T", "F", "L", "S"]
    static let names = ["Måndagar", "Tisdagar", "Onsdagar", "Torsdagar", "Fredagar", "Lördagar", "Söndagar"]
    private static let short = ["mån", "tis", "ons", "tors", "fre", "lör", "sön"]

    static func describe(_ days: [Int]?, _ time: String?) -> String {
        guard let time, let days = days.map({ Set($0.filter { (1...7).contains($0) }).sorted() }), !days.isEmpty else { return "" }
        let what: String
        switch days {
        case [1, 2, 3, 4, 5, 6, 7]: what = "Varje dag"
        case [1, 2, 3, 4, 5]: what = "Vardagar"
        case [6, 7]: what = "Helger"
        case let one where one.count == 1: what = names[one[0] - 1]
        default:
            let words = days.map { short[$0 - 1] }.joined(separator: ", ")
            what = words.prefix(1).uppercased() + words.dropFirst()
        }
        return what + " " + time
    }

    /// "07.30" som timme och minut.
    static func clock(_ time: String?) -> (hour: Int, minute: Int)? {
        let parts = (time ?? "").split(separator: ".").compactMap { Int($0) }
        return parts.count == 2 && (0...23).contains(parts[0]) && (0...59).contains(parts[1]) ? (parts[0], parts[1]) : nil
    }

    static func time(_ hour: Int, _ minute: Int) -> String { String(format: "%02d.%02d", hour, minute) }

    /// När den vaknar nästa gång: "18.00", "i morgon 07.30" eller "på lördag 09.00".
    static func soon(_ date: Date, now: Date, calendar: Calendar) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        let part = calendar.dateComponents([.hour, .minute, .weekday], from: date), clock = time(part.hour ?? 0, part.minute ?? 0)
        if days <= 0 { return clock }
        if days == 1 { return "i morgon " + clock }
        // Hos Apple är söndag dag 1.
        let name = names[((part.weekday ?? 2) + 5) % 7].lowercased().dropLast(2)
        return (days < 7 ? "på " : "nästa ") + name + " " + clock
    }
}

/// Något som hände vid sidan av svaret.
struct Note: Codable, Equatable, Hashable, Sendable {
    /// minns, glömde, rutin eller hjälpare.
    var sort: String
    var text: String
}

/// En hjälpare som undersöker en del av en stor fråga.
struct Helper: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: Int
    var name: String
    var text: String
    var done: Bool

    /// Hjälparna får figurer i tur och ordning.
    var animal: Animal { Animal.allCases[max(0, id - 1) % Animal.allCases.count] }
}

/// Länken i en notis eller i Dynamic Island: nous://chatt/<numret>
struct ChatLink: Equatable {
    let id: String

    init?(_ url: URL) {
        guard url.scheme == "nous", url.host() == "chatt", url.query() == nil, url.pathComponents.count == 2 else { return nil }
        let id = url.pathComponents[1]
        guard (1...64).contains(id.count), id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        self.id = id
    }

    static func url(_ id: String) -> URL? { URL(string: "nous://chatt/" + id) }
}
