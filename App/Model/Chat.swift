import Foundation

enum Mode: String, Codable, Sendable {
    case chat, bot
    /// Förr fanns ett läge för kod. De chattarna är vanliga chattar.
    init(from decoder: Decoder) throws { self = Mode(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .chat }
}

/// Sidorna, från vänster till höger: chatten, listan med bottar och chatten med en av dem.
enum Spot: Int, CaseIterable, Sendable { case chat, bots, bot }

struct Message: Codable, Identifiable, Equatable, Sendable {
    /// `rutin` är en bot som började jobba av sig själv. Texten är då när.
    enum Role: String, Codable, Sendable { case du, nous, rutin }
    var id: String
    var role: Role
    var text: String
    var at: Date
    /// Vilken hjärna som svarade.
    var brain: String?
    var stopped: Bool?
    /// Varför svaret inte blev klart.
    var fault: String?
    var sources: [Source]?
    /// Namnen på filerna som följde med frågan.
    var files: [String]?
    /// Numren på bilderna som följde med frågan.
    var photos: [String]?
    /// Vad som hände vid sidan av svaret.
    var notes: [Note]?
    /// Boten väntar på ett svar.
    var needs: Bool?
}

struct Source: Codable, Equatable, Sendable, Hashable {
    var title: String
    var url: String
}

/// En fil som text.
struct Attachment: Codable, Equatable, Sendable {
    static let limit = 200_000
    var name: String
    var text: String
}

/// En bild som JPEG, redan förminskad.
struct Photo: Codable, Equatable, Sendable, Identifiable {
    static let most = 4
    var id: String
    var data: Data
}

/// En chatt som innehåller det man söker efter.
struct Hit: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var snippet: String
}

struct Chat: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var title: String
    var mode: Mode
    var updated: Date
}

/// En hjärna som kan svara, till exempel datorn hemma eller molnet.
struct Brain: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var place: String
    var ready: Bool
}

struct Overview: Codable, Equatable, Sendable {
    var chats: [Chat]
    var brains: [Brain]
    /// Den valda hjärnan.
    var brain: String?
    var bots: [Bot]?
    /// Svaren som servern håller på med just nu.
    var open: [Open]?

    struct Open: Codable, Equatable, Sendable {
        var id: String
        var chat: String
    }
}

struct Ask: Codable, Equatable, Sendable {
    /// Appens eget nummer på frågan. Skickas samma igen efter ett avbrott hakar appen på samma svar.
    var id: String
    var chat: String
    var text: String
    var mode: Mode
    /// Gör om svaret på den här frågan i stället för att ställa en ny.
    var redo: String?
    var files: [Attachment]?
    var photos: [Photo]?
    /// Sista händelsen som appen har sett.
    var after = 0
    /// Följ bara ett svar som redan pågår. Finns det inte säger servern nej.
    var join: Bool?
    /// Säg till med en notis om ingen läser svaret.
    var tell = true
}

/// Det som servern berättar medan den svarar.
enum TurnEvent: Equatable, Sendable {
    case title(String)
    case thinking
    case searching(String)
    case helper(Helper)
    case text(String)
    case done(Message)
    case failed(String)
}

struct Numbered: Equatable, Sendable {
    var number: Int
    var event: TurnEvent
}

enum Wire {
    static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .millisecondsSince1970; return d }()
    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .millisecondsSince1970; return e }()

    /// En rad ur strömmen. Nil för tomma rader, livstecken och sorter som en äldre app inte känner till.
    static func event(_ line: String) throws -> Numbered? {
        guard !line.isEmpty else { return nil }
        struct Row: Decodable { let nr: Int?; let sort: String; let text: String?; let svar: Message?; let id: Int?; let name: String?; let state: String? }
        let row = try decoder.decode(Row.self, from: Data(line.utf8))
        let event: TurnEvent
        switch row.sort {
        case "titel": event = .title(row.text ?? "")
        case "tänker": event = .thinking
        case "söker": event = .searching(row.text ?? "")
        case "hjälpare": event = .helper(Helper(id: row.id ?? 0, name: row.name ?? "Hjälpare", text: row.text ?? "", done: row.state == "klar"))
        case "svarar": event = .text(row.text ?? "")
        case "klar":
            guard let message = row.svar else { throw CocoaError(.coderReadCorrupt) }
            event = .done(message)
        case "fel": event = .failed(row.text ?? "Det gick inte att svara.")
        default: return nil
        }
        return Numbered(number: row.nr ?? 0, event: event)
    }
}

extension Chat {
    /// När chatten senast användes: klockslag i dag, annars dag.
    func when(now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: updated), to: calendar.startOfDay(for: now)).day ?? 0
        let part = calendar.dateComponents([.hour, .minute, .day, .month], from: updated)
        switch days {
        case ...0: return String(format: "%02d.%02d", part.hour ?? 0, part.minute ?? 0)
        case 1: return "I går"
        default: return "\(part.day ?? 1) " + Self.months[(part.month ?? 1) - 1]
        }
    }

    static let months = ["jan", "feb", "mars", "apr", "maj", "juni", "juli", "aug", "sep", "okt", "nov", "dec"]
}

/// Chattlistans rubriker.
struct ChatGroup: Equatable, Identifiable {
    var id: String { name }
    let name: String
    let chats: [Chat]

    static func group(_ chats: [Chat], now: Date = .now, calendar: Calendar = .current) -> [ChatGroup] {
        let today = calendar.startOfDay(for: now)
        func name(_ date: Date) -> String {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
            switch days {
            case ...0: return "I dag"
            case 1: return "I går"
            case ...7: return "Förra veckan"
            case ...31: return "Förra månaden"
            default: return "Tidigare"
            }
        }
        var out: [ChatGroup] = []
        for chat in chats.sorted(by: { $0.updated > $1.updated }) {
            let title = name(chat.updated)
            if out.last?.name == title { out[out.count - 1] = ChatGroup(name: title, chats: out[out.count - 1].chats + [chat]) }
            else { out.append(ChatGroup(name: title, chats: [chat])) }
        }
        return out
    }
}

/// Parkopplingslänken, till exempel https://exempel.ts.net:10000/?kod=123456 eller nous://exempel.ts.net:10000/?kod=123456
struct PairingLink: Equatable {
    let server: URL
    let code: String

    init?(_ text: String) {
        guard var parts = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)), let host = parts.host, !host.isEmpty,
              let code = parts.queryItems?.first(where: { $0.name == "kod" })?.value, code.count == 6, code.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let local = host == "localhost" || host == "127.0.0.1"
        guard parts.scheme == "https" || parts.scheme == "nous" || (parts.scheme == "http" && local), parts.user == nil else { return nil }
        if parts.scheme == "nous" { parts.scheme = "https" }
        parts.query = nil
        parts.fragment = nil
        parts.path = ""
        guard let url = parts.url else { return nil }
        server = url
        self.code = code
    }
}
