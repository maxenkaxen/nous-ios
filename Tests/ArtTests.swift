import Foundation
import XCTest
@testable import Nous

/// Jämför teckningarna med design/motor.js, form för form.
final class ArtTests: XCTestCase {
    private struct Box: Decodable {
        let cx, cy, w: Double
        var frame: Frame { Frame(x: cx, y: cy, width: w) }
    }

    private struct Case: Decodable {
        let name: String, box: Box, t: Double
        let prev: String?, prevBox: Box?, prevTouch, m, show, open, touch, alpha, px: Double?
        let shapes: [[Value]]
    }

    private enum Value: Decodable {
        case text(String), number(Double)
        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            if let n = try? box.decode(Double.self) { self = .number(n) } else { self = .text(try box.decode(String.self)) }
        }
        var number: Double { if case .number(let n) = self { n } else { .nan } }
        var text: String { if case .text(let s) = self { s } else { "" } }
    }

    private func file(_ name: String) throws -> Data {
        #if os(Linux)
        let folder = ProcessInfo.processInfo.environment["NOUS"] ?? "."
        return try Data(contentsOf: URL(fileURLWithPath: "\(folder)/\(name == "nous-art" ? "design" : "Tests")/\(name).json"))
        #else
        let bundle = name == "nous-art" ? Bundle.main : Bundle(for: Self.self)
        return try Data(contentsOf: XCTUnwrap(bundle.url(forResource: name, withExtension: "json")))
        #endif
    }

    private func numbers(_ shape: Ink) -> (String, [Double]) {
        func flat(_ points: [Point]) -> [Double] { points.flatMap { [$0.x, $0.y] } }
        switch shape {
        case .glow(let c, let r, let o): return ("glow", [o, c.x, c.y, r])
        case .fill(let p, let o): return ("fill", [o, Double(p.count)] + flat(p.enumerated().filter { $0.offset % 7 == 0 }.map(\.element)))
        case .dot(let c, let r, let o): return ("dot", [o, c.x, c.y, r])
        case .dashed(let a, let b, let o): return ("dashed", [o] + flat([a, b]))
        case .pearl(let c, let r, let o): return ("pearl", [o, c.x, c.y, r])
        }
    }

    func testEveryShapeMatchesTheOriginal() throws {
        let gallery = try Gallery(file("nous-art"))
        let cases = try JSONDecoder().decode([Case].self, from: file("motor-facit"))
        XCTAssertGreaterThan(cases.count, 40)
        for c in cases {
            let label = "\(c.prev ?? "") \(c.name) t=\(c.t) m=\(c.m ?? 1)"
            var scene = ArtScene(motif: try XCTUnwrap(Motif(rawValue: c.name)), frame: c.box.frame)
            if let prev = c.prev { scene.previous = (try XCTUnwrap(Motif(rawValue: prev)), (c.prevBox ?? c.box).frame, c.prevTouch) }
            scene.progress = c.m ?? 1
            scene.show = c.show ?? 1
            scene.moment = Moment(time: c.t, open: c.open, touch: c.touch)
            scene.opacity = c.alpha ?? 1
            scene.thickness = c.px ?? 1.45
            let shapes = scene.shapes(from: gallery).map(numbers)
            XCTAssertEqual(shapes.map(\.0), c.shapes.map { $0[0].text }, label)
            for (mine, theirs) in zip(shapes, c.shapes) {
                let expected = theirs.dropFirst().map(\.number)
                XCTAssertEqual(mine.1.count, expected.count, label)
                let off = zip(mine.1, expected).map { abs($0 - $1) }.max() ?? 0
                XCTAssertLessThan(off, 0.001, "\(label) \(mine.0)")
            }
        }
    }

    func testBrokenDrawingsAreRefused() {
        XCTAssertThrowsError(try Gallery(Data("{}".utf8)))
        XCTAssertThrowsError(try Gallery(Data(#"{"hands":{"view":[0,0,1,1],"strokes":[{"g":"l","w":1,"a":1,"b":1,"p":[1,2]}]}}"#.utf8)))
    }
}
