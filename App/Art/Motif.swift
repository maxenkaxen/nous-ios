import Foundation

/// Motiven. Alla utom krumeluren finns i nous-art.json, med samma namn. Passaren där används inte längre.
enum Motif: String, CaseIterable, Sendable {
    case hands, think, lant, icar, shell, doodle
}

/// En punkt i vanliga tal. CGPoint blandar in CGFloat, som gör formlerna svårlästa.
struct Point: Sendable, Equatable { var x, y: Double }

/// En linje ur nous-art.json: alltid 72 punkter i motivets egna mått.
struct Stroke: Sendable {
    let group: String
    /// Vilken i ordningen linjen är inom sin grupp.
    let index: Int
    let width: Double
    /// Hur stor del av linjen som smalnar av i början och i slutet.
    let start: Double
    let end: Double
    let points: [Point]
    let length: Double
}

struct Drawing: Sendable {
    /// Motivets mitt och bredd i dess egna mått.
    let middle: Point
    let width: Double
    let height: Double
    /// Längsta linjen först. I den ordningen paras linjerna ihop när ett motiv blir ett annat.
    let strokes: [Stroke]
}

/// Alla teckningar, lästa en gång ur appens resurser.
struct Gallery: Sendable {
    static let pointCount = 72
    static let shared: Gallery = {
        guard let url = Bundle.main.url(forResource: "nous-art", withExtension: "json"), let data = try? Data(contentsOf: url), let gallery = try? Gallery(data) else {
            assertionFailure("nous-art.json saknas eller är trasig")
            return Gallery(drawings: [:])
        }
        return gallery
    }()

    let drawings: [Motif: Drawing]

    private init(drawings: [Motif: Drawing]) { self.drawings = drawings }

    init(_ data: Data) throws {
        struct File: Decodable {
            struct Line: Decodable { let g: String; let w, a, b: Double; let p: [Double] }
            let view: [Double]
            let strokes: [Line]
        }
        var drawings: [Motif: Drawing] = [:]
        for (name, file) in try JSONDecoder().decode([String: File].self, from: data) {
            guard let motif = Motif(rawValue: name) else { continue }
            guard file.view.count == 4, file.strokes.allSatisfy({ $0.p.count == 2 * Self.pointCount }) else { throw CocoaError(.fileReadCorruptFile) }
            var seen: [String: Int] = [:]
            let strokes = file.strokes.map { line in
                let points = stride(from: 0, to: line.p.count, by: 2).map { Point(x: line.p[$0], y: line.p[$0 + 1]) }
                let index = seen[line.g, default: 0]
                seen[line.g] = index + 1
                // Roten ur, inte hypot: den avrundas lika överallt, och snäckan har spegelvända linjer som är lika långa.
                let length = zip(points, points.dropFirst()).reduce(0.0) { sum, pair in
                    let dx = pair.1.x - pair.0.x, dy = pair.1.y - pair.0.y
                    return sum + (dx * dx + dy * dy).squareRoot()
                }
                return Stroke(group: line.g, index: index, width: line.w, start: line.a, end: line.b, points: points, length: length)
            }
            // Lika långa linjer behåller sin ordning, som i motor.js.
            let order = strokes.indices.sorted { strokes[$0].length != strokes[$1].length ? strokes[$0].length > strokes[$1].length : $0 < $1 }
            drawings[motif] = Drawing(middle: Point(x: file.view[0] + file.view[2] / 2, y: file.view[1] + file.view[3] / 2), width: file.view[2], height: file.view[3], strokes: order.map { strokes[$0] })
        }
        guard drawings.count == Motif.allCases.count - 1 else { throw CocoaError(.fileReadCorruptFile) }
        // Krumeluren är en enda linje. Var punkterna hamnar räknas ut i Moves.swift.
        let line = Stroke(group: "doodle", index: 0, width: 5.4, start: 0.12, end: 0.3, points: Array(repeating: Point(x: 0, y: 0), count: Self.pointCount), length: 1)
        drawings[.doodle] = Drawing(middle: Point(x: 0, y: 0), width: 100, height: 44, strokes: [line])
        self.drawings = drawings
    }
}
