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

    func testChatLinks() {
        XCTAssertEqual(Links.chat(URL(string: "nous://chatt/skata-1")!), "skata-1")
        for bad in ["nous://chatt/", "nous://chatt/a/b", "nous://chatt/a?x=1", "https://chatt/a", "nous://annat/a", "nous://chatt/a%2Fb"] { XCTAssertNil(Links.chat(URL(string: bad)!), bad) }
    }
}
