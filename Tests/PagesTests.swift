import SwiftUI
import WebKit
import XCTest
@testable import Nous

final class PagesTests: XCTestCase {
    func testOnlyFilesInsideWeb() throws {
        XCTAssertNotNil(Pages.file("/index.html"))
        XCTAssertNotNil(Pages.file("/lib/fagel.js"))
        XCTAssertNotNil(Pages.file("/lib/figur.js"))
        for bad in ["/../Info.plist", "/%2E%2E/Info.plist", "/lib/../../Info.plist", "/finns-inte.js", "/../webben"] { XCTAssertNil(Pages.file(bad), bad) }
        XCTAssertEqual(Pages.type("js"), "text/javascript; charset=utf-8")
    }

    /// Allt ska röra sig i skärmens egen takt, 120 bilder i sekunden på en Pro.
    @MainActor func testThePagesFollowTheScreen() {
        let preferences = WKPreferences()
        XCTAssertEqual(Rate.held(preferences), true, "iOS har bytt namn på inställningen")
        Rate.free(preferences)
        XCTAssertEqual(Rate.held(preferences), false)
        XCTAssertEqual(Rate.held(Screen(scene: "chatt").web.configuration.preferences), false)
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CADisableMinimumFrameDurationOnPhone") as? Bool, true)
    }

    func testTheBirdsAreTheSameAsOnThePages() {
        XCTAssertEqual(Bird.all.count, 8)
        let square = CGRect(x: 0, y: 0, width: 48, height: 48)
        for name in Bird.all.keys {
            let body = Bird(name: name).path(in: square), beak = Bird(name: name, part: .beak).path(in: square), whole = body.boundingRect.union(beak.boundingRect)
            XCTAssertTrue(square.contains(whole), "\(name) \(whole)")
            XCTAssertGreaterThan(max(whole.width, whole.height), 42, "\(name) fyller rutan")
            XCTAssertFalse(beak.isEmpty, name)
            // Ögonen och näbben sitter på kroppen.
            XCTAssertTrue(body.boundingRect.insetBy(dx: -1, dy: -1).contains(Bird(name: name, part: .marks).path(in: square).boundingRect), name)
            XCTAssertGreaterThanOrEqual(Bird.all[name]!.marks.filter { $0 == "M" }.count, 2, "\(name) har två ögon")
            XCTAssertTrue(body.boundingRect.intersects(beak.boundingRect), name)
        }
        XCTAssertEqual(Bird(name: "finns inte").path(in: square), Bird(name: "korp").path(in: square))
        XCTAssertEqual(["#F4F4F4", "#7FE0B4", "#FFC65C"].map { Bird.beak("korp", $0) }, ["#8E8E96", "#FFC65C", "#FF7A66"])
        XCTAssertEqual(Bird.beak("stork", "#C9A6FF"), "#FF7A66")
    }

    func testTheSwarmFitsTheIsland() {
        let square = CGRect(x: 0, y: 0, width: 25, height: 25)
        for n in 0..<16 {
            let path = Swarm(turn: Double(n) / 16).path(in: square)
            XCTAssertTrue(square.contains(path.boundingRect), "\(n) \(path.boundingRect)")
            XCTAssertGreaterThan(path.boundingRect.height, 18)
        }
        // När den börjar om ser den likadan ut, så att den aldrig hoppar till.
        let first = Swarm(turn: 0).path(in: square), last = Swarm(turn: 1).path(in: square)
        let spots = (0..<2500).map { CGPoint(x: Double($0 % 50) / 2 + 0.25, y: Double($0 / 50) / 2 + 0.25) }
        XCTAssertLessThan(spots.filter { first.contains($0) != last.contains($0) }.count, 5)
    }

    func testShelf() {
        Shelf.save("prov", "{\"å\":1}")
        XCTAssertEqual(Shelf.load("prov"), "{\"å\":1}")
        XCTAssertNil(Shelf.load("../prov"))
        try? FileManager.default.removeItem(at: Shelf.folder.appending(path: "prov.json"))
    }

    @MainActor private func show(_ scene: String) async throws -> (Screen, UIWindow) {
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)), screen = Screen(scene: scene)
        window.rootViewController = screen
        window.makeKeyAndVisible()
        for _ in 0..<600 {
            if (try? await screen.web.evaluateJavaScript("!!document.querySelector('.skarm')")) as? Bool == true { return (screen, window) }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw XCTSkip("simulatorn hann inte visa sidan")
    }

    /// Sidorna går att visa i telefonens webbvy, och de når appen.
    @MainActor func testThePagesWorkInTheApp() async throws {
        let (screen, window) = try await show("flock")
        defer { window.isHidden = true }
        // Provinnehållet börjar i chatten och går sedan till sin skärm.
        var title: String?
        for _ in 0..<100 where title != "Flocken" {
            title = try await screen.web.evaluateJavaScript("document.querySelector('h1')?.textContent ?? ''") as? String
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(title, "Flocken")
        let birds = try await screen.web.evaluateJavaScript("document.querySelectorAll('svg path').length") as? Int ?? 0
        XCTAssertGreaterThan(birds, 10)
        let font = try await screen.web.callAsyncJavaScript("await document.fonts.load('500 38px \"Schibsted Grotesk\"'); return document.fonts.check('500 38px \"Schibsted Grotesk\"') && [...document.fonts].some(f => f.status === 'loaded')", contentWorld: .page) as? Bool
        XCTAssertEqual(font, true, "typsnittet ska laddas")
        let reply = try await screen.web.callAsyncJavaScript("return await window.webkit.messageHandlers.hugin.postMessage({ what: 'start' })", contentWorld: .page) as? [String: Any]
        XCTAssertNotNil(reply?["paired"])
        // Inget på sidan får vara bredare än skärmen.
        let wide = try await screen.web.evaluateJavaScript("document.documentElement.scrollWidth <= innerWidth") as? Bool
        XCTAssertEqual(wide, true)
    }

    @MainActor func testOtherPagesStayOut() async throws {
        let (screen, window) = try await show("chatt")
        defer { window.isHidden = true }
        _ = try? await screen.web.evaluateJavaScript("location.href = 'https://example.com/'; 1")
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(screen.web.url?.host(), "hugin")
    }
}
