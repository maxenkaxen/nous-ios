import XCTest
@testable import Nous

/// Låtsas vara servern. Svaret kommer i de bitar som testet bestämmer.
final class FakeServer: URLProtocol {
    nonisolated(unsafe) static var answer: (URLRequest) -> (Int, [Data]) = { _ in (404, []) }
    nonisolated(unsafe) static var asked: [URLRequest] = []

    static func open(_ answer: @escaping (URLRequest) -> (Int, [Data])) {
        (self.answer, asked) = (answer, [])
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FakeServer.self]
        Server.session = URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        Self.asked.append(request)
        let (status, parts) = Self.answer(request)
        guard status > 0 else { client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost)); return }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        for part in parts { client?.urlProtocol(self, didLoad: part) }
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class ServerTests: XCTestCase {
    private let server = Server(server: URL(string: "https://exempel.ts.net:10001")!, token: "pahittad")

    func testTheKeyOnlyGoesToTheServer() {
        XCTAssertEqual(server.request("GET", "laget")?.url?.absoluteString, "https://exempel.ts.net:10001/api/laget")
        XCTAssertEqual(server.request("GET", "laget")?.value(forHTTPHeaderField: "Authorization"), "Bearer pahittad")
        XCTAssertEqual(server.request("GET", "dator?bot=skata")?.url?.query(), "bot=skata")
        for bad in ["../hemligt", "/annan", "a/../../b"] { XCTAssertNil(server.request("GET", bad), bad) }
        XCTAssertNil(server.request("PUT", "laget"))
    }

    func testRowsArriveWhole() async {
        // En rad delad mitt i ett å, och ett radtecken från Unicode som inte ska dela raden.
        let rows = "{\"text\":\"två\"}\n{\"text\":\"a\u{2028}b\"}\n", raw = Data(rows.utf8), cut = Data("{\"text\":\"tv".utf8).count + 1
        FakeServer.open { _ in (200, [raw.prefix(cut), raw.dropFirst(cut)]) }
        var heard: [String] = []
        let reply = await server.stream("fragor", "{}") { heard.append($0) }
        XCTAssertEqual(reply, Server.Reply(status: 200, text: ""))
        XCTAssertEqual(heard, ["{\"text\":\"två\"}\n", "{\"text\":\"a\u{2028}b\"}\n"])
        XCTAssertEqual(FakeServer.asked.first?.httpMethod, "POST")
    }

    func testTheReasonForANoComesThrough() async {
        FakeServer.open { _ in (409, [Data("{\"fel\":\"Boten svarar redan.\"}".utf8)]) }
        let reply = await server.stream("fragor", "{}") { _ in XCTFail("inga rader") }
        XCTAssertEqual(reply, Server.Reply(status: 409, text: "{\"fel\":\"Boten svarar redan.\"}"))
        FakeServer.open { _ in (0, []) }
        let lost = await server.http("GET", "laget", nil)
        XCTAssertEqual(lost.status, 0)
    }

    func testPairing() async throws {
        let link = try XCTUnwrap(PairingLink("nous://exempel.ts.net:10001/?kod=123456"))
        XCTAssertEqual(link.server.absoluteString, "https://exempel.ts.net:10001")
        XCTAssertEqual(link, PairingLink("https://exempel.ts.net:10001/?kod=123456"))
        for bad in ["http://exempel.ts.net/?kod=123456", "https://exempel.ts.net/?kod=12345", "https://exempel.ts.net/", "https://kim@example.com/?kod=123456"] { XCTAssertNil(PairingLink(bad), bad) }
        FakeServer.open { _ in (200, [Data("{\"nyckel\":\"ny\"}".utf8)]) }
        let made = try await Server.pair(link)
        XCTAssertEqual(made, Server(server: link.server, token: "ny"))
        FakeServer.open { _ in (403, [Data("{\"fel\":\"Koden är använd.\"}".utf8)]) }
        do { _ = try await Server.pair(link); XCTFail("koden är använd") } catch { XCTAssertEqual((error as? Server.Refused)?.why, "Koden är använd.") }
    }

    /// Siri och genvägarna frågar utan att appen syns.
    func testAskingWithoutTheApp() async {
        let rows = "{\"nr\":1,\"sort\":\"svarar\",\"text\":\"Åt\"}\n{\"nr\":2,\"sort\":\"klar\",\"svar\":{\"id\":\"a\",\"text\":\"Åtta minuter.\"}}\n"
        FakeServer.open { ($0.url?.path().hasSuffix("fragor") ?? false) ? (200, [Data(rows.utf8)]) : (200, [Data("{}".utf8)]) }
        let answer = await server.ask("Hur länge ska ägget koka?")
        XCTAssertEqual(answer, "Åtta minuter.")
        XCTAssertEqual(FakeServer.asked.count, 2, "en fråga, och sedan är svaret läst")
        XCTAssertTrue(FakeServer.asked.last?.url?.path().hasPrefix("/api/last/") ?? false)
        FakeServer.open { _ in (200, [Data("{\"nr\":1,\"sort\":\"svarar\",\"text\":\"Åt\"}\n".utf8)]) }
        let late = await server.ask("Hej")
        XCTAssertEqual(late, "Det tar en stund. Du får en notis när svaret är klart.")
        FakeServer.open { _ in (429, [Data("{\"fel\":\"Vänta lite.\"}".utf8)]) }
        let no = await server.ask("Hej")
        XCTAssertEqual(no, "Vänta lite.")
        FakeServer.open { _ in (0, []) }
        let lost = await server.ask("Hej")
        XCTAssertEqual(lost, "Jag når inte servern. Kolla att Tailscale är på.")
    }

    /// Orten får följa med en fråga om vädret, men aldrig gatan.
    func testTheStreetStaysInThePhone() {
        XCTAssertEqual(Place.rough("Exempelgatan 1, Vasastan, 411 00 Göteborg, Sverige", short: "Exempelgatan 1, Göteborg", city: "Göteborg", region: "Sverige"), "Vasastan, Göteborg, Sverige")
        XCTAssertEqual(Place.rough("Exempelgatan 1, 111 00 Stockholm, Sverige", short: "Exempelgatan 1", city: "Stockholm", region: "Sverige"), "Stockholm, Sverige")
        XCTAssertEqual(Place.rough("Kaféet, Exempelgatan 1, 111 00 Stockholm, Sverige", short: "Exempelgatan 1, Stockholm", city: "Stockholm", region: "Sverige"), "Stockholm, Sverige")
        XCTAssertEqual(Place.rough(nil, short: nil, city: "Singapore", region: "Singapore"), "Singapore")
        XCTAssertNil(Place.rough("Exempelgatan 1", short: nil, city: nil, region: nil))
    }

    @MainActor func testWaitingOnlyAWhile() async {
        let soon = Soon<Int>()
        let none = await soon.wait(0.05) {}
        XCTAssertNil(none)
        let one = await soon.wait(5) { soon.give(1) }
        XCTAssertEqual(one, 1)
        soon.give(2)
    }

    /// Hugin minns saker om den som äger telefonen. Är den låst ska Siri inte svara.
    func testSiriNeedsAnUnlockedPhone() { XCTAssertEqual(AskHugin.authenticationPolicy, .requiresAuthentication) }

    /// Widgetarnas länkar, och menyn när man håller inne ikonen.
    func testTheDoors() {
        for door in Door.allCases {
            XCTAssertEqual(Links.door(door.link), door)
            XCTAssertNil(Links.chat(door.link))
            XCTAssertNil(PairingLink(door.link.absoluteString))
        }
        for bad in ["nous://ny?x=1", "nous://ny/a", "https://ny", "nous://annat", "nous://chatt/ny"] { XCTAssertNil(Links.door(URL(string: bad)!), bad) }
        let items = Bundle.main.object(forInfoDictionaryKey: "UIApplicationShortcutItems") as? [[String: Any]] ?? []
        XCTAssertEqual(items.compactMap { ($0["UIApplicationShortcutItemType"] as? String).flatMap(Door.init(rawValue:)) }, [.ny, .prata, .bottar])
    }

    func testChatLinks() {
        XCTAssertEqual(Links.chat(URL(string: "nous://chatt/skata-1")!), "skata-1")
        for bad in ["nous://chatt/", "nous://chatt/a/b", "nous://chatt/a?x=1", "https://chatt/a", "nous://annat/a", "nous://chatt/a%2Fb"] { XCTAssertNil(Links.chat(URL(string: bad)!), bad) }
    }
}
