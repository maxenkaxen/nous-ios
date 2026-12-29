import XCTest
@testable import Nous

final class AnimalTests: XCTestCase {
    private func beasts() throws -> [Animal: Beast] {
        #if os(iOS)
        return Beast.all
        #else
        return try Beast.read(Data(contentsOf: URL(fileURLWithPath: (ProcessInfo.processInfo.environment["NOUS"] ?? ".") + "/design/djur.json")))
        #endif
    }

    func testAllAnimalsAreThereAndFitTheirBox() throws {
        let all = try beasts()
        XCTAssertEqual(Set(all.keys), Set(Animal.allCases))
        for (animal, beast) in all {
            for shut in [false, true] {
                let gaze = Gaze(x: 1, y: 1, shut: shut), points = (beast.body(size: 200, weight: 3) + beast.eyes(size: 200, weight: 3, gaze: gaze)).flatMap { $0 }
                XCTAssertTrue(points.allSatisfy { $0.x > -6 && $0.x < 206 && $0.y > -6 && $0.y < 206 }, animal.rawValue)
            }
            XCTAssertFalse(beast.pupils.isEmpty)
            XCTAssertEqual(beast.dots(size: 100, gaze: Gaze(shut: true)).count, beast.dots.count)
            // Ett streck i taget.
            XCTAssertLessThan(beast.body(size: 100, weight: 2, show: 0.3).count, beast.lines.count)
            XCTAssertEqual(beast.body(size: 100, weight: 2, show: 1).count, beast.lines.count)
        }
    }

    func testEyesReadBlinkAndSleep() {
        let reading = stride(from: 0.0, to: 30, by: 0.05).map { Gaze.at($0, .working) }
        XCTAssertLessThan(reading.map(\.x).min() ?? 0, -0.8)
        XCTAssertGreaterThan(reading.map(\.x).max() ?? 0, 0.8)
        XCTAssertTrue(reading.allSatisfy { abs($0.x) <= 1 && abs($0.y) <= 1 })
        let blinks = reading.filter(\.shut).count
        XCTAssertTrue((8...60).contains(blinks), "\(blinks)")
        XCTAssertTrue(Gaze.at(3, .asleep).shut)
        // Mellan två bilder flyttar sig blicken aldrig så långt att det ser ut som ett hopp, utom när den byter rad.
        let awake = stride(from: 0.0, to: 30, by: 1 / 30).map { Gaze.at($0, .awake).x }
        XCTAssertTrue(zip(awake, awake.dropFirst()).allSatisfy { abs($0 - $1) < 0.25 })
    }

    /// Dynamic Island tas bort av iOS om teckningarna väger för mycket. Så här många punkter blir det med alla hjälpare.
    func testTheIslandStaysLight() throws {
        let all = try beasts(), looks = [-0.9, -0.3, 0.3, 0.9].map { Gaze(x: $0, y: 0.6) }
        func shapes(_ animal: Animal, _ size: Double, _ weight: Double, _ gazes: [Gaze]) -> [[Point]] {
            guard let beast = all[animal] else { return [] }
            return beast.body(size: size, weight: weight) + gazes.flatMap { beast.eyes(size: size, weight: weight, gaze: $0) }
        }
        for animal in Animal.allCases {
            let figure = [58.0, 56, 29, 27].flatMap { shapes(animal, $0, 0.7 + $0 * 0.02, looks) }
            let crew = Animal.allCases.prefix(6).flatMap { shapes($0, 27, 1.2, [Gaze(y: 0.6)]) }, everything = figure + crew + crew
            let before = everything.reduce(0) { $0 + $1.count }, after = everything.reduce(0) { $0 + Pen.lean($1).count }
            print("ön \(animal.rawValue): \(before) punkter blir \(after)")
            XCTAssertLessThan(after, 5500, animal.rawValue)
            // Formen är densamma: ingen borttagen punkt ligger längre bort än så från den nya linjen.
            for shape in everything {
                let slim = Pen.lean(shape)
                XCTAssertTrue(shape.allSatisfy { p in zip(slim, slim.dropFirst()).contains { Self.distance(p, $0, $1) < 0.11 } })
            }
        }
    }

    private static func distance(_ p: Point, _ a: Point, _ b: Point) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, long = dx * dx + dy * dy
        let t = long > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / long)) : 0
        return hypot(p.x - a.x - t * dx, p.y - a.y - t * dy)
    }
}
