import Foundation
import XCTest
@testable import Nous

final class ScriptTests: XCTestCase {
    private func hand() throws -> Hand {
        #if os(Linux)
        return try Hand(Data(contentsOf: URL(fileURLWithPath: (ProcessInfo.processInfo.environment["NOUS"] ?? ".") + "/design/handstil.json")))
        #else
        return try XCTUnwrap(Hand.shared)
        #endif
    }

    func testEverythingTheAppWritesHasItsLetters() throws {
        let hand = try hand()
        for text in ["Hej, jag är Nous", "Koppla ihop oss", "Vad behöver du\nhjälp med?", "Vad ska vi bygga?", "Tappade kontakten", "Nous", "Tänker", "Söker på nätet", "Svarar"] {
            for dots in [true, false] {
                let script = try XCTUnwrap(Script(text, size: 50, dots: dots, hand: hand), text)
                XCTAssertEqual(script.dots, dots ? 3 : 0)
                XCTAssertGreaterThan(script.time, 0.5)
                for p in script.shapes().joined() { XCTAssertTrue(p.x >= 0 && p.x <= script.width && p.y >= 0 && p.y <= script.height, "\(text) \(p) utanför \(script.width) × \(script.height)") }
            }
        }
        XCTAssertNil(Script("漢字", size: 50, hand: hand))
        XCTAssertNil(Script("", size: 50, hand: hand))
    }

    func testAllLettersFitTheirLine() throws {
        let hand = try hand()
        for sign in hand.glyphs.keys {
            let script = try XCTUnwrap(Script(String(sign), size: 100, hand: hand))
            for p in script.shapes().joined() { XCTAssertTrue(p.y >= 0 && p.y <= script.height && p.x > -25 && p.x < script.width + 25, "\(sign) \(p)") }
        }
    }

    func testTheTextGrowsStrokeByStroke() throws {
        let script = try XCTUnwrap(Script("Tänker", size: 40, dots: true, hand: hand()))
        let counts = [0, 0.2, 0.5, 0.8, 1].map { script.shapes(show: $0).count }
        XCTAssertEqual(counts.first, 0)
        XCTAssertEqual(counts, counts.sorted())
        XCTAssertEqual(counts.last, script.strokes.count - 3)
        XCTAssertEqual(script.dot(0, after: 0).opacity, 0)
        XCTAssertEqual(script.dot(0, after: 0.6).opacity, 1)
        XCTAssertEqual(script.dot(2, after: 0.6).opacity, 0)
        XCTAssertEqual(script.dot(2, after: 1.6).opacity, 1)
    }

    func testThePenKeepsUpWithoutJumping() {
        var at = 0.0, time = 0.0
        while at < 2000 {
            let next = Quill.next(at, total: 2000, seconds: 1 / 30)
            XCTAssertGreaterThan(next, at)
            XCTAssertLessThan(next - at, 24)
            (at, time) = (next, time + 1 / 30)
        }
        XCTAssertLessThan(time, 7)
        XCTAssertEqual(Quill.next(50, total: 20, seconds: 1), 20)
    }

    @MainActor func testOnlyTheChatBeingWrittenIsCut() {
        let quill = Quill()
        XCTAssertEqual(quill.written("Hej på dig", in: "a"), "Hej på dig")
        quill.start("a")
        XCTAssertEqual(quill.written("Hej på dig", in: "a"), "")
        XCTAssertEqual(quill.written("Hej på dig", in: "b"), "Hej på dig")
        XCTAssertFalse(quill.write(total: 10, seconds: 0.05))
        XCTAssertEqual(quill.written("Hej på dig", in: "a"), "Hej")
        for _ in 0..<20 { _ = quill.write(total: 10, seconds: 0.1) }
        XCTAssertTrue(quill.write(total: 10, seconds: 0.1))
        quill.stop()
        XCTAssertNil(quill.chat)
    }

    func testHalfWrittenMarksAreHidden() {
        for (text, shown) in [
            ("ger **Gm", "ger **Gm**"), ("ger **Gm*", "ger **Gm**"), ("ger **Gm** o", "ger **Gm** o"), ("ger **", "ger "), ("ger **Gm och ", "ger **Gm och**"),
            ("kör `fly", "kör `fly`"), ("Hej\n#", "Hej"), ("Hej\n-", "Hej"), ("Hej\n``", "Hej"), ("Hej\n| a | b", "Hej"), ("Hej\n| a | b |\n|--", "Hej"),
            ("Hej\n| a |\n|---|\n| G", "Hej\n| a |\n|---|\n| G"), ("```py\na = **b", "```py\na = **b"), ("Hej\n", "Hej\n"), ("", "")
        ] { XCTAssertEqual(Block.partial(text), shown, text) }
    }

    /// Skriver ett helt svar tecken för tecken: inget steg får krascha eller visa halva tecken för fetstil.
    func testAWholeAnswerCanBeWritten() {
        for text in [Demo.chords, Demo.code] {
            for n in 0...text.count {
                for case .text(let part) in Block.parse(Block.partial(String(text.prefix(n)))) {
                    XCTAssertEqual(part.components(separatedBy: "**").count % 2, 1, part)
                    XCTAssertFalse(part.hasPrefix("|"), part)
                }
            }
        }
    }
}
