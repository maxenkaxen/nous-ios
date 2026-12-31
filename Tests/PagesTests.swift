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

    /// Var på vägen fältet ska vara efter så många sekunder.
    private func wanted(_ motion: Motion, _ seconds: Double) -> Double {
        let i = max(0, min(60, seconds / motion.seconds * 60)), n = min(59, Int(i))
        return motion.steps[n] + (motion.steps[n + 1] - motion.steps[n]) * (i - Double(n))
    }

    /// Fältet ska röra sig som tangentbordet. Kurvan jämförs med en vy som iOS själv flyttar.
    @MainActor func testTheCurveIsTheSameAsTheKeyboards() async throws {
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)), view = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        window.addSubview(view)
        for curve in [7, 0, 3] {
            let motion = Motion.read(view, seconds: 0.4, curve: curve)
            XCTAssertEqual(motion.steps.count, 61, "kurva \(curve)")
            guard motion.steps.count == 61 else { continue }
            XCTAssertEqual(motion.steps[0], 0, accuracy: 0.001)
            XCTAssertEqual(motion.steps[60], 1, accuracy: 0.02)
            view.center.x = 0
            UIView.animate(withDuration: 0.4, delay: 0, options: UIView.AnimationOptions(rawValue: UInt(curve) << 16)) { view.center.x = 100 }
            var seen = 0, near = 0
            for _ in 0..<60 {
                try await Task.sleep(for: .milliseconds(6))
                guard let move = view.layer.animationKeys()?.compactMap({ view.layer.animation(forKey: $0) }).first, move.beginTime > 0 else { continue }
                let before = view.layer.convertTime(CACurrentMediaTime(), from: nil), x = view.layer.presentation()?.position.x ?? 0, after = view.layer.convertTime(CACurrentMediaTime(), from: nil)
                guard after - before < 0.004, x > 0 else { continue }
                // Det som syns kan vara en bildruta gammalt, och på en långsam Mac några till. Före får det aldrig vara.
                let t = before - move.beginTime
                XCTAssertGreaterThan(x / 100, wanted(motion, t - 0.1) - 0.02, "kurva \(curve) efter \(t) s, \(type(of: move))")
                XCTAssertLessThan(x / 100, wanted(motion, t + 0.01) + 0.02, "kurva \(curve) efter \(t) s, \(type(of: move))")
                seen += 1
                if x / 100 > wanted(motion, t - 0.03) - 0.02 { near += 1 }
            }
            XCTAssertGreaterThan(seen, 5, "kurva \(curve)")
            XCTAssertGreaterThan(Double(near), Double(seen) * 0.7, "kurva \(curve), \(near) av \(seen)")
            view.layer.removeAllAnimations()
        }
        XCTAssertEqual(Motion.read(view, seconds: 0, curve: 7).seconds, 0)
    }

    /// Med det riktiga tangentbordet framme sitter fältet åtta punkter ovanför det.
    @MainActor func testTheFieldSitsOnTheKeyboard() async throws {
        let (screen, window) = try await show("chatt")
        defer { window.isHidden = true }
        screen.view.keyboardLayoutGuide.usesBottomSafeArea = false
        let low = "Math.round(document.querySelector('.falt').getBoundingClientRect().bottom)"
        try await Task.sleep(for: .seconds(1))
        let all = Int(screen.view.bounds.height)
        let rest = try await screen.web.evaluateJavaScript(low) as? Int
        XCTAssertEqual(rest, all - 22, "webbvyn är lika hög som skärmen")
        _ = try await screen.web.evaluateJavaScript("document.querySelector('.falt textarea').focus(); 1")
        var high = 0
        for _ in 0..<80 where high < 100 {
            try await Task.sleep(for: .milliseconds(100))
            screen.view.layoutIfNeeded()
            high = Int(screen.view.keyboardLayoutGuide.layoutFrame.height.rounded())
        }
        guard high >= 100 else { throw XCTSkip("simulatorn visade inget tangentbord") }
        try await Task.sleep(for: .seconds(1))
        high = Int(screen.view.keyboardLayoutGuide.layoutFrame.height.rounded())
        let up = try await screen.web.evaluateJavaScript(low) as? Int ?? 0
        XCTAssertEqual(Double(up), Double(all - high - 8), accuracy: 2, "tangentbordet är \(high) högt")
        _ = try await screen.web.evaluateJavaScript("document.activeElement.blur(); 1")
        try await Task.sleep(for: .seconds(1.5))
        let down = try await screen.web.evaluateJavaScript(low) as? Int
        XCTAssertEqual(down, all - 22)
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

    /// iOS stänger ofta sidan när appen ligger i bakgrunden. En notis eller en genväg ska ändå öppna rätt ställe, både innan appen har märkt det och medan sidan läses in igen.
    @MainActor func testAClosedPageStillOpensTheRightPlace() async throws {
        let (screen, window) = try await show("chatt")
        defer { window.isHidden = true }
        func close() throws {
            guard screen.web.responds(to: NSSelectorFromString("_webProcessIdentifier")), let id = screen.web.value(forKey: "_webProcessIdentifier") as? pid_t, id > 0, kill(id, SIGKILL) == 0 else { throw XCTSkip("sidan gick inte att stänga härifrån") }
        }
        func arrives(_ title: String) async throws {
            var seen: String?
            for _ in 0..<400 where seen != title {
                try await Task.sleep(for: .milliseconds(100))
                seen = (try? await screen.web.evaluateJavaScript("document.querySelector('h1')?.textContent ?? ''")) as? String
            }
            XCTAssertEqual(seen, title)
        }
        try await arrives("Vad undrar du?")
        try close()
        Bridge.shared.open(try XCTUnwrap(URL(string: "nous://chatt/duva")))
        try await arrives("Duvan")
        // Ett samtal får inte leva vidare utan att det syns.
        _ = await Bridge.shared.answer("rost", ["do": "sag", "id": "prov", "text": "Hej"])
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        try close()
        try await Task.sleep(for: .milliseconds(300))
        Bridge.shared.open(try XCTUnwrap(URL(string: "nous://bottar")))
        Bridge.shared.visible(true)
        guard UIApplication.shared.applicationState == .active else { return }
        try await arrives("Flocken")
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "samtalet ska vara slut")
    }

    @MainActor func testOtherPagesStayOut() async throws {
        let (screen, window) = try await show("chatt")
        defer { window.isHidden = true }
        _ = try? await screen.web.evaluateJavaScript("location.href = 'https://example.com/'; 1")
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(screen.web.url?.host(), "hugin")
    }
}
