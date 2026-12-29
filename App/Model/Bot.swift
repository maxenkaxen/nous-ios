import Foundation

/// En egen liten hjälpreda med ett jobb, ett minne och kanske en tid då den jobbar av sig själv.
struct Bot: Codable, Identifiable, Equatable, Sendable {
    enum State: String, Codable, Sendable {
        case working = "jobbar", dreaming = "drömmer", asking = "fråga", done = "klar", waiting = "väntar", resting = "vilar"
        /// En nyare server kan ha fler lägen.
        init(from decoder: Decoder) throws { self = State(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .resting }
    }

    var id: String
    var name: String
    var role: String
    var figure: String
    var on: Bool
    /// Rutinen i ord, till exempel "Vardagar 07.30 och 18.00". Tom utan rutin.
    var when: String
    var days: [Int]?
    var times: [String]?
    /// När den vaknar av sig själv nästa gång.
    var next: Date?
    var state: State
    /// Vad den gör eller sa senast.
    var line: String
    var at: Date
    /// Det senaste den drömde.
    var dream: Dream?

    var animal: Animal { Animal(rawValue: figure) ?? .uggla }

    /// Den somnar när det har varit lugnt i tio minuter. Den som väntar på ett svar håller sig vaken.
    func sleeps(now: Date = .now) -> Bool {
        switch state {
        case .dreaming: true
        case .waiting, .resting: now.timeIntervalSince(at) > 600
        case .working, .asking, .done: false
        }
    }

    /// Det som står under namnet i listan.
    func news(now: Date = .now, calendar: Calendar = .current) -> String {
        switch state {
        case .working: return line.isEmpty ? "Jobbar" : line
        case .dreaming: return "Drömmer och ordnar sina minnen"
        case .waiting where next != nil && sleeps(now: now): return "Vaknar " + Routine.soon(next ?? now, now: now, calendar: calendar)
        case .waiting where line.isEmpty, .resting where line.isEmpty: return "Skriv när du vill något"
        default: return line.isEmpty ? "Vilar" : line
        }
    }
}

/// En dröm: vad den handlade om, och hur många minnen som ordnades under tiden.
struct Dream: Codable, Equatable, Sendable {
    var text: String
    var at: Date
    var kept: Int
    var dropped: Int
}

/// Något boten ska höra av sig om utöver rutinen.
struct Plan: Codable, Identifiable, Equatable, Sendable {
    var id: Int
    var at: Date
    var text: String
    /// Användaren bad om det. Annars kom boten på det själv.
    var asked: Bool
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
    var plans: [Plan]

    private enum Key: String, CodingKey { case memory, wakes }

    init(bot: Bot, draft: BotDraft, memory: [Memory], plans: [Plan] = []) { (self.bot, self.draft, self.memory, self.plans) = (bot, draft, memory, plans) }

    init(from decoder: Decoder) throws {
        bot = try Bot(from: decoder)
        draft = try BotDraft(from: decoder)
        let box = try decoder.container(keyedBy: Key.self)
        memory = try box.decodeIfPresent([Memory].self, forKey: .memory) ?? []
        plans = try box.decodeIfPresent([Plan].self, forKey: .wakes) ?? []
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
    /// Klockslagen gäller alla dagarna.
    var times: [String]?
    var remembers: String?
    var asks: String?
    /// Hur gärna den hör av sig på eget initiativ: 0 aldrig, 1 lagom, 2 ofta.
    var drive: Int?

    var animal: Animal { Animal(rawValue: figure) ?? .uggla }
    var when: String { Routine.describe(days, times) }

    private enum Key: String, CodingKey { case name, role, figure, job, days, times, remembers, asks, drive }

    init(name: String, role: String, figure: String, job: String, days: [Int]? = nil, times: [String]? = nil, remembers: String? = nil, asks: String? = nil, drive: Int? = nil) {
        (self.name, self.role, self.figure, self.job, self.days, self.times, self.remembers, self.asks, self.drive) = (name, role, figure, job, days, times, remembers, asks, drive)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(name, forKey: .name)
        try c.encode(role, forKey: .role)
        try c.encode(figure, forKey: .figure)
        try c.encode(job, forKey: .job)
        // Null tar bort rutinen. Saknas fälten låter servern den vara.
        try c.encode(days, forKey: .days)
        try c.encode(times.map(Routine.tidy), forKey: .times)
        try c.encodeIfPresent(remembers, forKey: .remembers)
        try c.encodeIfPresent(asks, forKey: .asks)
        try c.encodeIfPresent(drive, forKey: .drive)
    }
}

/// Tiderna i ord. Samma ord som servern använder.
enum Routine {
    static let letters = ["M", "T", "O", "T", "F", "L", "S"]
    static let names = ["Måndagar", "Tisdagar", "Onsdagar", "Torsdagar", "Fredagar", "Lördagar", "Söndagar"]
    private static let short = ["mån", "tis", "ons", "tors", "fre", "lör", "sön"]

    /// Så många gånger om dagen kan en rutin köras.
    static let most = 6

    /// I ordning och utan dubbletter.
    static func tidy(_ times: [String]) -> [String] { Set(times).sorted() }

    /// En tid till, en som inte redan används och helst senare på dagen.
    static func another(_ times: [String]) -> String? {
        guard times.count < most else { return nil }
        let free = ["08.00", "12.00", "18.00", "21.00", "15.00", "10.00", "06.00"].filter { !times.contains($0) }
        return free.first { $0 > (times.max() ?? "") } ?? free.first
    }

    static func describe(_ days: [Int]?, _ times: [String]?) -> String {
        guard let times = times.map(tidy), let last = times.last, let days = days.map({ Set($0.filter { (1...7).contains($0) }).sorted() }), !days.isEmpty else { return "" }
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
        return what + " " + (times.count > 1 ? times.dropLast().joined(separator: ", ") + " och " : "") + last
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
        if days > 13 {
            let day = calendar.dateComponents([.day, .month], from: date)
            return "\(day.day ?? 1) \(Chat.months[(day.month ?? 1) - 1]) \(clock)"
        }
        // Hos Apple är söndag dag 1.
        let name = names[((part.weekday ?? 2) + 5) % 7].lowercased().dropLast(2)
        return (days < 7 ? "på " : "nästa ") + name + " " + clock
    }
}

/// Något som hände vid sidan av svaret.
struct Note: Codable, Equatable, Hashable, Sendable {
    /// minns, glömde, rutin, påminner, återkommer, avbokat, initiativ eller hjälpare.
    var sort: String
    var text: String

    /// Raden i chatten. När boten har planerat något själv visas bara när, för resten är en lapp till den själv.
    var words: String {
        switch sort {
        case "glömde": "Glömde en sak som inte stämmer längre"
        case "påminner": "Påminner " + text
        case "återkommer": "Hör av sig " + (text.range(of: ": ").map { String(text[..<$0.lowerBound]) } ?? text)
        case "avbokat": "Tog bort något inplanerat"
        case "initiativ", "hjälpare": text
        default: "Minns: " + text
        }
    }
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
