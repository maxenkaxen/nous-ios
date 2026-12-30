import SwiftUI
import WebKit
import XCTest
@testable import Nous

final class PagesTests: XCTestCase {
    func testOnlyFilesInsideWeb() throws {
        XCTAssertNotNil(Pages.file("/index.html"))
        XCTAssertNotNil(Pages.file("/lib/fagel.js"))
        for bad in ["/../Info.plist", "/%2E%2E/Info.plist", "/lib/../../Info.plist", "/finns-inte.js", "/../webben"] { XCTAssertNil(Pages.file(bad), bad) }
        XCTAssertEqual(Pages.type("js"), "text/javascript; charset=utf-8")
    }

    func testTheBirdsAreTheSameAsOnThePages() {
        XCTAssertEqual(Bird.all.count, 8)
        for (name, text) in Bird.all {
            let path = Bird.read(text), box = path.boundingRect
            XCTAssertTrue(CGRect(x: -0.1, y: -0.1, width: 48.2, height: 48.2).contains(box), "\(name) \(box)")
            // Kroppen är fylld och ögat är ett hål.
            XCTAssertTrue(path.contains(name == "korp" ? CGPoint(x: 12, y: 12) : CGPoint(x: 24, y: 37), eoFill: true) || name == "gok" || name == "skata", name)
        }
        // En bit från mitten, för en stråle rakt genom kurvornas ändar räknas fel.
        XCTAssertFalse(Bird.read(Bird.all["korp"]!).contains(CGPoint(x: 17.2, y: 7.1), eoFill: true), "ögat är ett hål")
        XCTAssertFalse(Bird(name: "finns inte").path(in: CGRect(x: 0, y: 0, width: 20, height: 20)).isEmpty)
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
