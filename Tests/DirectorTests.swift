import XCTest
@testable import Nous

final class DirectorTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 1_000_000)
    private func cue(_ motif: Motif, written: Bool = true) -> Cue { Cue(motif: motif, frame: Frame(x: 100, y: 100, width: 180), written: written) }
    private func seen(_ director: Director, _ seconds: Double) -> [ArtScene] { director.scenes(at: zero + seconds, calm: false, thickness: 1.45) }

    func testThePenDoodlesBeforeTheThinker() {
        var director = Director()
        director.show(cue(.think), at: zero)
        XCTAssertEqual(seen(director, 0.3).map(\.motif), [.doodle])
        XCTAssertEqual(seen(director, 1.0).map(\.motif), [.doodle])
        let grown = seen(director, 1.5)
        XCTAssertEqual(grown.map(\.motif), [.think])
        XCTAssertEqual(grown.first?.previous?.motif, .doodle)
        XCTAssertEqual(grown.first?.grows, true)
        XCTAssertGreaterThanOrEqual(seen(director, 2.75)[0].show, 1)
    }

    func testAQuickAnswerNeverShowsTheThinker() {
        var director = Director()
        director.show(cue(.hands, written: false), at: zero - 5)
        director.show(cue(.think), at: zero)
        XCTAssertEqual(seen(director, 0.2).map(\.motif), [.hands, .doodle])
        director.show(nil, at: zero + 1)
        // Krumeluren rätas ut och försvinner, även om tiden för tänkaren hinner passera.
        let last = seen(director, 1.2)
        XCTAssertEqual(last.map(\.motif), [.doodle])
        XCTAssertLessThan(last[0].moment.open ?? 1, 0.5)
        XCTAssertTrue(seen(director, 1.4).isEmpty)
    }

    func testASearchTakesOverTheDoodle() {
        var director = Director()
        director.show(cue(.think), at: zero)
        director.show(cue(.lant), at: zero + 0.6)
        let scene = seen(director, 0.8)
        XCTAssertEqual(scene.map(\.motif), [.lant])
        XCTAssertEqual(scene.first?.previous?.motif, .doodle)
        // Efter sökningen ritas tänkaren direkt, utan en ny krumelur.
        director.show(cue(.think), at: zero + 5)
        XCTAssertEqual(seen(director, 5.2).map(\.motif), [.lant, .think])
    }
}
