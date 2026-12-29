import Foundation

/// Tjänsten på servern. Svaren strömmar som en rad JSON i taget.
struct HTTPService: Service {
    let server: URL
    let token: String

    /// Livstecken kommer var femte sekund, så tjugo sekunders tystnad betyder att linan är död.
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 3600
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.httpCookieStorage = nil
        return URLSession(configuration: c)
    }()

    static func pair(_ link: PairingLink) async throws -> HTTPService {
        struct Reply: Decodable { let nyckel: String }
        let data = try await send(request(link.server, "POST", "api/parkoppla", body: ["kod": link.code]))
        guard let reply = try? Wire.decoder.decode(Reply.self, from: data) else { throw ServiceError.refused("Det där är inte Nous server.") }
        return HTTPService(server: link.server, token: reply.nyckel)
    }

    func overview() async throws -> Overview { try await get("api/laget") }
    func messages(_ chat: String) async throws -> [Message] { try await get("api/chattar/\(chat)") }
    func search(_ text: String) async throws -> [Hit] { try await get("api/sok", ["q": text]) }
    func photo(_ id: String) async throws -> Data { try await call("GET", "api/bilder/\(id)") }
    func stop(_ ask: String) async throws { _ = try await call("POST", "api/fragor/\(ask)/stopp") }
    func delete(_ chat: String) async throws { _ = try await call("DELETE", "api/chattar/\(chat)") }
    func rename(_ chat: String, _ title: String) async throws { _ = try await call("POST", "api/chattar/\(chat)", ["title": title]) }
    func choose(_ brain: String) async throws { _ = try await call("POST", "api/hjarna", ["id": brain]) }
    func read(_ chat: String) async throws { _ = try await call("POST", "api/last/\(chat)") }

    func bot(_ id: String) async throws -> BotDetail { try await get("api/bottar/\(id)") }
    func save(_ id: String, _ draft: BotDraft) async throws { _ = try await call("POST", "api/bottar/\(id)", draft) }
    func turn(_ id: String, on: Bool) async throws { _ = try await call("POST", "api/bottar/\(id)", ["on": on]) }
    func run(_ id: String) async throws { _ = try await call("POST", "api/bottar/\(id)/kor") }
    func deleteBot(_ id: String) async throws { _ = try await call("DELETE", "api/bottar/\(id)") }
    func forget(_ memory: Int) async throws { _ = try await call("DELETE", "api/minnen/\(memory)") }
    func dream(_ id: String) async throws { _ = try await call("POST", "api/bottar/\(id)/drom") }
    func cancel(_ plan: Int) async throws { _ = try await call("DELETE", "api/planer/\(plan)") }

    func suggest(_ text: String, earlier: BotDraft?) async throws -> BotDraft {
        struct Wish: Encodable { let text: String; let earlier: BotDraft? }
        // Claude tänker en stund, och under tiden kommer inga livstecken.
        let data = try await call("POST", "api/bottar/forslag", Wish(text: text, earlier: earlier), patience: 120)
        do { return try Wire.decoder.decode(BotDraft.self, from: data) } catch { throw ServiceError.refused("Förslaget gick inte att läsa. Försök igen.") }
    }

    /// Säger till servern att telefonen visar nyheterna själv. Ger dem som redan har visats eller lästs.
    func claim(_ ids: [String]) async throws -> [String] {
        try Wire.decoder.decode([String].self, from: try await call("POST", "api/visad", ["ids": ids]))
    }

    /// Förfrågan som iOS håller öppen medan appen är stängd. Servern svarar först när chatten har något nytt.
    func waiting(_ chat: String) -> URLRequest {
        var request = Self.request(server, "GET", "api/vantan/\(chat)", token: token)
        request.timeoutInterval = 26 * 60
        return request
    }

    func ask(_ ask: Ask) -> AsyncThrowingStream<Numbered, Error> {
        AsyncThrowingStream { out in
            let work = Task {
                do {
                    let request = Self.request(server, "POST", "api/fragor", token: token, body: ask)
                    let (bytes, response) = try await Self.session.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var data = Data()
                        for try await byte in bytes.prefix(4000) { data.append(byte) }
                        throw Self.fault(status, data)
                    }
                    for try await line in bytes.lines { if let row = try Wire.event(line) { out.yield(row) } }
                    out.finish()
                } catch { out.finish(throwing: Self.translate(error)) }
            }
            out.onTermination = { _ in work.cancel() }
        }
    }

    private func get<T: Decodable>(_ path: String, _ query: [String: String] = [:]) async throws -> T {
        let data = try await Self.send(Self.request(server, "GET", path, query, token: token))
        do { return try Wire.decoder.decode(T.self, from: data) } catch { throw ServiceError.refused("Appen förstod inte svaret. Det kan behövas en nyare version.") }
    }

    private func call(_ method: String, _ path: String, _ body: (some Encodable)? = String?.none, patience: Double? = nil) async throws -> Data {
        var request = Self.request(server, method, path, token: token, body: body)
        if let patience { request.timeoutInterval = patience }
        return try await Self.send(request)
    }

    private static func request(_ server: URL, _ method: String, _ path: String, _ query: [String: String] = [:], token: String? = nil, body: (some Encodable)? = String?.none) -> URLRequest {
        var url = server.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query.map { URLQueryItem(name: $0.key, value: $0.value) }) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try? Wire.encoder.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private static func send(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw fault(status, data) }
            return data
        } catch { throw translate(error) }
    }

    private static func fault(_ status: Int, _ data: Data) -> ServiceError {
        struct Reply: Decodable { let fel: String }
        if status == 401 { return .unpaired }
        guard (400..<500).contains(status), let reply = try? Wire.decoder.decode(Reply.self, from: data) else { return .lost }
        return .refused(reply.fel)
    }

    private static func translate(_ error: Error) -> Error {
        if error is ServiceError || error is CancellationError { return error }
        return (error as? URLError)?.code == .cancelled ? CancellationError() : ServiceError.lost
    }
}
