import Foundation
import Security

/// Tjänsten på servern. Sidan säger vad den vill hämta, men adressen och nyckeln finns bara här.
struct Server: Codable, Equatable, Sendable {
    let server: URL
    let token: String

    /// Det som sidan får tillbaka. 0 betyder att servern inte gick att nå.
    struct Reply: Equatable, Sendable { var status: Int; var text: String }

    /// Livstecken kommer var femte sekund i ett svar, så tjugo sekunders tystnad betyder att linan är död.
    static let quiet = 20.0
    nonisolated(unsafe) static var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForResource = 3600
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.httpCookieStorage = nil
        return URLSession(configuration: c)
    }()

    /// Nil om sökvägen inte hör till tjänsten.
    func request(_ way: String, _ path: String, _ body: String? = nil, patience: Double = 45) -> URLRequest? {
        guard ["GET", "POST", "DELETE"].contains(way), !path.contains(".."), !path.hasPrefix("/"), let url = URL(string: server.absoluteString.trimmingSuffix("/") + "/api/" + path), url.host() == server.host(), url.port == server.port else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = way
        request.timeoutInterval = patience
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = Data(body.utf8)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    func http(_ way: String, _ path: String, _ body: String?) async -> Reply {
        guard let request = request(way, path, body, patience: path == "minnen" ? 150 : 45) else { return Reply(status: 400, text: "") }
        guard let (data, response) = try? await Self.session.data(for: request), let status = (response as? HTTPURLResponse)?.statusCode else { return Reply(status: 0, text: "") }
        return Reply(status: status, text: String(decoding: data, as: UTF8.self))
    }

    /// Ett svar som kommer rad för rad. Bara hela rader lämnas vidare.
    func stream(_ path: String, _ body: String?, row: (String) async -> Void) async -> Reply {
        guard let request = request("POST", path, body, patience: Self.quiet) else { return Reply(status: 400, text: "") }
        do {
            let (bytes, response) = try await Self.session.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            var line = Data()
            for try await byte in bytes {
                line.append(byte)
                guard status == 200 else { if line.count > 4000 { break } else { continue } }
                if byte == 0x0A { await row(String(decoding: line, as: UTF8.self)); line.removeAll(keepingCapacity: true) }
            }
            return Reply(status: status, text: status == 200 ? "" : String(decoding: line, as: UTF8.self))
        } catch { return Reply(status: 0, text: "") }
    }

    func photo(_ id: String) async -> Data? {
        guard let request = request("GET", "bilder/" + id), let (data, response) = try? await Self.session.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// Säger till servern att telefonen visar nyheterna själv. Ger dem som redan har visats eller lästs.
    func claim(_ ids: [String]) async -> [String]? {
        guard let body = try? JSONEncoder().encode(["ids": ids]) else { return nil }
        let reply = await http("POST", "visad", String(decoding: body, as: UTF8.self))
        return reply.status == 200 ? try? JSONDecoder().decode([String].self, from: Data(reply.text.utf8)) : nil
    }

    /// Förfrågan som iOS håller öppen medan appen är stängd. Servern svarar först när chatten har något nytt.
    func waiting(_ chat: String) -> URLRequest? { request("GET", "vantan/" + chat, patience: 26 * 60) }

    struct Refused: Error { let why: String }

    static func pair(_ link: PairingLink) async throws -> Server {
        struct Made: Decodable { let nyckel: String }
        struct Fault: Decodable { let fel: String }
        var request = URLRequest(url: link.server.appending(path: "api/parkoppla"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["kod": link.code])
        guard let (data, response) = try? await session.data(for: request) else { throw Refused(why: "Jag når inte servern. Kolla att Tailscale är på och öppna länken igen.") }
        if (response as? HTTPURLResponse)?.statusCode == 200, let made = try? JSONDecoder().decode(Made.self, from: data) { return Server(server: link.server, token: made.nyckel) }
        throw Refused(why: (try? JSONDecoder().decode(Fault.self, from: data))?.fel ?? "Det där är inte Hugins server.")
    }
}

private extension String {
    func trimmingSuffix(_ end: String) -> String { hasSuffix(end) ? String(dropLast(end.count)) : self }
}

/// Serverns adress och nyckel, i telefonens nyckelring. Lämnar aldrig telefonen.
enum Keys {
    private static let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "se.nous.app", kSecAttrAccount: "server"]

    static func load() -> Server? {
        var item: CFTypeRef?
        let find = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(find as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(Server.self, from: data)
    }

    static func save(_ server: Server) -> Bool {
        clear()
        guard let data = try? JSONEncoder().encode(server) else { return false }
        let add = query.merging([kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 }
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func clear() { SecItemDelete(query as CFDictionary) }
}

enum Links {
    static func isID(_ id: String) -> Bool { (1...64).contains(id.count) && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } }

    /// Chatten i nous://chatt/numret, som notiserna och Dynamic Island öppnar.
    static func chat(_ url: URL) -> String? {
        guard url.scheme == "nous", url.host() == "chatt", url.query() == nil, url.pathComponents.count == 2, isID(url.pathComponents[1]) else { return nil }
        return url.pathComponents[1]
    }

    /// nous://ny, nous://prata och nous://bottar, från widgetarna.
    static func door(_ url: URL) -> Door? {
        guard url.scheme == "nous", url.query() == nil, url.path().isEmpty, url.port == nil else { return nil }
        return url.host().flatMap(Door.init(rawValue:))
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
