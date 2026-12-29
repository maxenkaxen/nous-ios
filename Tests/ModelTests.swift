import Foundation
import XCTest
@testable import Nous

final class ModelTests: XCTestCase {
    func testAnswerBecomesBlocks() {
        let text = "Hej **du**.\nEn rad till.\n\n## Så här\n1. Först\n2. Sedan\n   mer om det\n- Punkt\n\n| | |\n|---|---|\n| G | 320033 |\n| Em7 | 022033 |\n\n> citat\n\n```swift\nlet a = 1\n\n# inte rubrik\n```\nSlut."
        XCTAssertEqual(Block.parse(text), [
            .text("Hej **du**.\nEn rad till."), .heading("Så här"),
            .list([.init(mark: "1.", depth: 0, text: "Först"), .init(mark: "2.", depth: 0, text: "Sedan\nmer om det"), .init(mark: "•", depth: 0, text: "Punkt")]),
            .table(head: ["", ""], rows: [["G", "320033"], ["Em7", "022033"]]), .quote("citat"),
            .code(language: "swift", "let a = 1\n\n# inte rubrik"), .text("Slut.")
        ])
    }

    func testEveryPartOfAStreamCanBeDrawn() {
        let text = "Text\n\n```py\nprint(1)\n```\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n- ett\n  - två\n\n1) tre"
        for n in 0...text.count { _ = Block.parse(String(text.prefix(n))) }
        XCTAssertEqual(Block.parse("```py\nprint(1)"), [.code(language: "py", "print(1)")])
        XCTAssertEqual(Block.parse("#tagg och 2027 är året"), [.text("#tagg och 2027 är året")])
        XCTAssertEqual(Block.parse("| a \\| b | c |\n|--|--|"), [.table(head: ["a | b", "c"], rows: [])])
        XCTAssertEqual(Block.parse(""), [])
    }

    func testStreamRows() throws {
        XCTAssertNil(try Wire.event(""))
        XCTAssertNil(try Wire.event(#"{"sort":"liv"}"#))
        XCTAssertEqual(try Wire.event(#"{"nr":3,"sort":"söker","text":"gitarr"}"#), Numbered(number: 3, event: .searching("gitarr")))
        XCTAssertEqual(try Wire.event(#"{"nr":4,"sort":"svarar","text":"å\n"}"#), Numbered(number: 4, event: .text("å\n")))
        let done = try Wire.event(#"{"nr":9,"sort":"klar","svar":{"id":"s1","role":"nous","text":"Hej","at":1799082300000,"brain":"moln"}}"#)
        XCTAssertEqual(done?.event, .done(Message(id: "s1", role: .nous, text: "Hej", at: Date(timeIntervalSince1970: 1_799_082_300), brain: "moln")))
        XCTAssertThrowsError(try Wire.event("{"))
    }

    func testChatsAreGroupedByDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let now = Date(timeIntervalSince1970: 1_799_082_300)
        let chat = { (id: String, days: Double) in Chat(id: id, title: id, mode: .chat, updated: now.addingTimeInterval(-days * 86_400)) }
        let sections = ChatGroup.group([chat("d", 5), chat("a", 0), chat("c", 1), chat("b", 0.1), chat("e", 20), chat("f", 400)], now: now, calendar: calendar)
        XCTAssertEqual(sections.map(\.name), ["I dag", "I går", "Förra veckan", "Förra månaden", "Tidigare"])
        XCTAssertEqual(sections[0].chats.map(\.id), ["a", "b"])
    }

    func testPairingLink() {
        let link = PairingLink(" https://exempel.ts.net:10000/?kod=123456\n")
        XCTAssertEqual(link?.server.absoluteString, "https://exempel.ts.net:10000")
        XCTAssertEqual(link?.code, "123456")
        XCTAssertEqual(PairingLink("nous://exempel.ts.net:10000/?kod=123456"), link)
        XCTAssertNotNil(PairingLink("http://127.0.0.1:8794/?kod=123456"))
        for bad in ["", "hej", "http://exempel.ts.net/?kod=123456", "https://exempel.ts.net/", "https://exempel.ts.net/?kod=12345", "https://exempel.ts.net/?kod=12345a", "https:///?kod=123456"] {
            XCTAssertNil(PairingLink(bad), bad)
        }
    }
}
