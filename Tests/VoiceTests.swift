import XCTest
@testable import Nous

final class VoiceTests: XCTestCase {
    func testWordsAreNeverHeardTwice() {
        var words = Transcript()
        words.hear("Boka en", closes: false, firstSound: 1)
        words.hear("Boka en tid", closes: true, firstSound: 1)
        words.hear("Boka en tid på", closes: false, firstSound: 1)
        XCTAssertEqual(words.words.joined(separator: " "), "Boka en tid på")
        words.hear("Boka en tid på måndag", closes: true, firstSound: 1)
        words.hear("klockan tio", closes: true, firstSound: 9)
        XCTAssertEqual(words.words.joined(separator: " "), "Boka en tid på måndag klockan tio")
    }

    func testAPauseInTheMiddleIsNotTheEnd() {
        XCTAssertGreaterThan(TurnSilence.patience("Jag vill boka en"), TurnSilence.patience("Jag vill boka en tid."))
        XCTAssertLessThan(TurnSilence.patience("Vad är klockan?"), 0.6)
        var turn = TurnSilence()
        XCTAssertFalse(turn.ready("Hej där Hugin.", level: 0, at: 0))
        XCTAssertFalse(turn.ready("Hej där Hugin.", level: 0, at: 0.3))
        XCTAssertTrue(turn.ready("Hej där Hugin.", level: 0, at: 2))
        XCTAssertFalse(TurnSilence().changed > 0)
    }

    func testEachVoiceSoundsLikeItself() {
        func one(_ id: String, _ name: String, male: Bool = false, quality: Int = 1) -> Mouth.Known { Mouth.Known(id: id, name: name, male: male, quality: quality) }
        let many = [one("a", "Alva", quality: 2), one("o", "Oskar", male: true), one("k", "Klara", quality: 2)]
        XCTAssertEqual(["Saga", "Brage", "Embla"].map { Mouth.look($0, among: many).voice }, ["a", "o", "k"])
        // Med en enda röst i telefonen skiljer tonen dem åt.
        let few = ["Saga", "Brage", "Embla"].map { Mouth.look($0, among: [one("a", "Alva")]) }
        XCTAssertEqual(Set(few.map(\.voice)), ["a"])
        XCTAssertEqual(Set(few.map(\.pitch)).count, 3)
        XCTAssertNil(Mouth.look("Saga", among: []).voice)
    }

    /// Säger två meningar på riktigt. Sidan får veta när varje mening börjar och slutar, i rätt ordning.
    @MainActor func testSentencesAreSpokenInOrder() async throws {
        var heard: [String] = []
        let voice = Voice { what, data in if what != "niva" { heard.append(what + " " + (data["id"] as? String ?? "?")) } }
        _ = await voice.answer("sag", id: "ett", text: "Hej.", voice: "Saga")
        _ = await voice.answer("sag", id: "två", text: "Hej då.", voice: "Brage")
        for _ in 0..<250 where heard.count < 4 { try await Task.sleep(for: .milliseconds(100)) }
        _ = await voice.answer("sluta", id: "", text: "", voice: nil)
        // En Mac utan ljud säger ingenting alls. Då går det inte att prova här.
        try XCTSkipIf(heard.isEmpty, "simulatorn har inget ljud")
        XCTAssertEqual(heard, ["sager ett", "sagt ett", "sager två", "sagt två"])
    }

    func testMailLink() {
        let link = Sheets.mailLink(to: ["kim@example.com"], subject: "Hej & hå", body: "Rad ett\nRad två")
        XCTAssertEqual(link?.absoluteString, "mailto:kim@example.com?subject=Hej%20%26%20h%C3%A5&body=Rad%20ett%0ARad%20tv%C3%A5")
    }
}
