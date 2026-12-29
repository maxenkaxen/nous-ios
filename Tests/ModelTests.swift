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

final class BotTests: XCTestCase {
    func testBotsAreReadAsTheServerWritesThem() throws {
        let row = #"{"id":"b1","name":"Rut","role":"Morgonbrevet","figure":"hare","on":true,"when":"Vardagar 07.30","days":[1,2,3,4,5],"time":"07.30","next":1799082300000,"state":"fråga","line":"Hej","at":1799082300000,"job":"Berätta vädret.","remembers":"","asks":"","memory":[{"id":3,"text":"Ingen sport","at":1799082300000}]}"#
        let detail = try Wire.decoder.decode(BotDetail.self, from: Data(row.utf8))
        XCTAssertEqual(detail.bot.state, .asking)
        XCTAssertEqual(detail.bot.animal, .hare)
        XCTAssertEqual(detail.draft.job, "Berätta vädret.")
        XCTAssertEqual(detail.draft.when, "Vardagar 07.30")
        XCTAssertEqual(detail.memory.map(\.text), ["Ingen sport"])
        // En nyare server, och en bot utan rutin.
        let new = row.replacingOccurrences(of: "fråga", with: "dansar").replacingOccurrences(of: "[1,2,3,4,5]", with: "null").replacingOccurrences(of: #""07.30","next":1799082300000"#, with: #"null,"next":null"#).replacingOccurrences(of: "hare", with: "drake")
        let bot = try Wire.decoder.decode(Bot.self, from: Data(new.utf8))
        XCTAssertEqual(bot.state, .resting)
        XCTAssertEqual(bot.animal, .uggla)
        XCTAssertNil(bot.next)
        // Null tar bort rutinen på servern, så fälten måste skickas.
        let sent = try JSONSerialization.jsonObject(with: Wire.encoder.encode(BotDraft(name: "A", role: "B", figure: "bi", job: "C"))) as? [String: Any]
        XCTAssertTrue(sent?["days"] is NSNull && sent?["time"] is NSNull)
        XCTAssertNil(sent?["asks"])
        // En äldre server har inga bottar.
        XCTAssertNil(try Wire.decoder.decode(Overview.self, from: Data(#"{"chats":[],"brains":[],"brain":"claude"}"#.utf8)).bots)
    }

    func testTimesInWords() throws {
        XCTAssertEqual([[1, 2, 3, 4, 5], [7, 6], [5, 1], [3], [1, 2, 3, 4, 5, 6, 7]].map { Routine.describe($0, "18.00") }, ["Vardagar 18.00", "Helger 18.00", "Mån, fre 18.00", "Onsdagar 18.00", "Varje dag 18.00"])
        XCTAssertEqual(Routine.describe([], "18.00"), "")
        XCTAssertEqual(Routine.describe(nil, nil), "")
        XCTAssertEqual(Routine.clock("07.05")?.minute, 5)
        XCTAssertNil(Routine.clock("24.00"))
        XCTAssertEqual(Routine.time(7, 5), "07.05")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let tuesday = Date(timeIntervalSince1970: 1_798_560_000)
        let soon = { (hours: Double) in Routine.soon(tuesday.addingTimeInterval(hours * 3600), now: tuesday, calendar: calendar) }
        XCTAssertEqual(soon(1), "18.00")
        XCTAssertEqual(soon(12), "i morgon 05.00")
        XCTAssertEqual(soon(4 * 24), "på lördag 17.00")
        XCTAssertEqual(soon(7 * 24), "nästa tisdag 17.00")
    }

    func testLinksOnlyOpenChats() throws {
        func link(_ text: String) -> String? { URL(string: text).flatMap { ChatLink($0) }?.id }
        XCTAssertEqual(link("nous://chatt/b1-c_2"), "b1-c_2")
        XCTAssertEqual(ChatLink.url("b1").flatMap { ChatLink($0) }?.id, "b1")
        for bad in ["nous://chatt/", "nous://chatt/a/b", "nous://chatt/a%2Fb", "https://chatt/b1", "nous://exempel.ts.net:10000/?kod=123456", "nous://chatt/b1?kod=123456"] { XCTAssertNil(link(bad), bad) }
        XCTAssertNil(PairingLink("nous://chatt/b1"))
    }

    func testHelpersComeThroughTheWire() throws {
        XCTAssertEqual(try Wire.event(#"{"nr":7,"sort":"hjälpare","id":2,"name":"Jämför priser","state":"klar","text":"Klar, 3 sidor"}"#), Numbered(number: 7, event: .helper(Helper(id: 2, name: "Jämför priser", text: "Klar, 3 sidor", done: true))))
        XCTAssertEqual(Helper(id: 1, name: "", text: "", done: false).animal, .uggla)
        XCTAssertEqual(Helper(id: 9, name: "", text: "", done: false).animal, .uggla)
    }
}
