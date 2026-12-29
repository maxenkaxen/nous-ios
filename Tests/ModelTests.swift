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
        let row = #"{"id":"b1","name":"Rut","role":"Morgonbrevet","figure":"hare","on":true,"when":"Vardagar 07.30 och 18.00","days":[1,2,3,4,5],"times":["07.30","18.00"],"time":"07.30","next":1799082300000,"drive":2,"dream":{"text":"Månen","at":1799082300000,"kept":2,"dropped":1},"state":"fråga","line":"Hej","at":1799082300000,"job":"Berätta vädret.","remembers":"","asks":"","memory":[{"id":3,"text":"Ingen sport","at":1799082300000}],"wakes":[{"id":7,"at":1799082300000,"text":"Ring","asked":true}]}"#
        let detail = try Wire.decoder.decode(BotDetail.self, from: Data(row.utf8))
        XCTAssertEqual(detail.bot.state, .asking)
        XCTAssertEqual(detail.bot.animal, .hare)
        XCTAssertEqual(detail.draft.job, "Berätta vädret.")
        XCTAssertEqual(detail.draft.when, "Vardagar 07.30 och 18.00")
        XCTAssertEqual(detail.draft.drive, 2)
        XCTAssertEqual(detail.bot.dream?.text, "Månen")
        XCTAssertEqual(detail.plans.map(\.text), ["Ring"])
        XCTAssertEqual(detail.memory.map(\.text), ["Ingen sport"])
        // En nyare server, och en bot utan rutin.
        let new = row.replacingOccurrences(of: "fråga", with: "dansar").replacingOccurrences(of: "[1,2,3,4,5]", with: "null").replacingOccurrences(of: #"["07.30","18.00"]"#, with: "null").replacingOccurrences(of: #""next":1799082300000"#, with: #""next":null"#).replacingOccurrences(of: "hare", with: "drake")
        let bot = try Wire.decoder.decode(Bot.self, from: Data(new.utf8))
        XCTAssertEqual(bot.state, .resting)
        XCTAssertEqual(bot.animal, .uggla)
        XCTAssertNil(bot.next)
        // Null tar bort rutinen på servern, så fälten måste skickas.
        let sent = try JSONSerialization.jsonObject(with: Wire.encoder.encode(BotDraft(name: "A", role: "B", figure: "bi", job: "C"))) as? [String: Any]
        XCTAssertTrue(sent?["days"] is NSNull && sent?["times"] is NSNull)
        XCTAssertNil(sent?["asks"])
        let tidy = try JSONSerialization.jsonObject(with: Wire.encoder.encode(BotDraft(name: "A", role: "B", figure: "bi", job: "C", days: [1], times: ["18.00", "07.30", "18.00"]))) as? [String: Any]
        XCTAssertEqual(tidy?["times"] as? [String], ["07.30", "18.00"])
        // Kodläget finns inte längre, men chattarna är kvar.
        XCTAssertEqual(try Wire.decoder.decode([Mode].self, from: Data(#"["chat","kod","bot"]"#.utf8)), [.chat, .chat, .bot])
        // En äldre server har inga bottar.
        XCTAssertNil(try Wire.decoder.decode(Overview.self, from: Data(#"{"chats":[],"brains":[],"brain":"claude"}"#.utf8)).bots)
    }

    func testTimesInWords() throws {
        XCTAssertEqual([[1, 2, 3, 4, 5], [7, 6], [5, 1], [3], [1, 2, 3, 4, 5, 6, 7]].map { Routine.describe($0, ["18.00"]) }, ["Vardagar 18.00", "Helger 18.00", "Mån, fre 18.00", "Onsdagar 18.00", "Varje dag 18.00"])
        XCTAssertEqual(Routine.describe([], ["18.00"]), "")
        XCTAssertEqual(Routine.describe([1], []), "")
        XCTAssertEqual(Routine.describe([1, 2, 3, 4, 5], ["18.00", "07.30", "12.00", "12.00"]), "Vardagar 07.30, 12.00 och 18.00")
        XCTAssertEqual(Routine.another(["08.00"]), "12.00")
        XCTAssertEqual(Routine.another(["22.15"]), "08.00")
        XCTAssertNil(Routine.another(["1", "2", "3", "4", "5", "6"]))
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
        XCTAssertEqual(soon(20 * 24), "18 jan 17.00")
    }

    func testBotsFallAsleepWhenItIsQuiet() {
        let now = Date.now
        func bot(_ state: Bot.State, _ minutes: Double) -> Bot { Bot(id: "b", name: "Rut", role: "", figure: "hare", on: true, when: "", next: now.addingTimeInterval(9e6), state: state, line: "Hej", at: now.addingTimeInterval(-minutes * 60)) }
        XCTAssertFalse(bot(.waiting, 2).sleeps(now: now))
        XCTAssertEqual(bot(.waiting, 2).news(now: now), "Hej")
        XCTAssertTrue(bot(.waiting, 12).sleeps(now: now))
        XCTAssertTrue(bot(.waiting, 12).news(now: now).hasPrefix("Vaknar "))
        XCTAssertTrue(bot(.dreaming, 0).sleeps(now: now))
        for state in [Bot.State.asking, .done, .working] { XCTAssertFalse(bot(state, 99).sleeps(now: now)) }
    }

    func testNotesInWords() {
        XCTAssertEqual(Note(sort: "återkommer", text: "tors 31 dec. 18.00: Fråga hur: det gick").words, "Hör av sig tors 31 dec. 18.00")
        XCTAssertEqual(Note(sort: "påminner", text: "i morgon 19.00: Skjortan").words, "Påminner i morgon 19.00: Skjortan")
        XCTAssertEqual(Note(sort: "minns", text: "Ingen sport").words, "Minns: Ingen sport")
    }

    func testGreetingsFollowTheClockAndCanBeWritten() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)))
        var seen = Set<String>()
        for hour in 0..<(14 * 24) {
            let now = start.addingTimeInterval(Double(hour) * 3600), all = Greeting.all(now, calendar)
            seen.formUnion(all)
            XCTAssertTrue(all.contains(Greeting.text("chatt \(hour)", now: now, calendar: calendar)))
        }
        XCTAssertGreaterThan(seen.count, 25)
        XCTAssertTrue(seen.contains("Gott nytt år!\nVad ska vi fira?"))
        for text in seen {
            let lines = text.split(separator: "\n")
            XCTAssertEqual(lines.count, 2, text)
            XCTAssertTrue(lines.allSatisfy { $0.count <= 19 }, text)
            XCTAssertTrue(text.unicodeScalars.allSatisfy { "!%&()+,-./0123456789:;?ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzÄÅÉÖÜäåéöü \n".unicodeScalars.contains($0) }, text)
        }
        let morning = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 7)))
        XCTAssertEqual(Greeting.text("a", now: morning, calendar: calendar), Greeting.text("a", now: morning, calendar: calendar))
        XCTAssertGreaterThan(Set((0..<60).map { Greeting.text("chatt \($0)", now: morning, calendar: calendar) }).count, 6)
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
