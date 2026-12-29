import Foundation

/// Handstilen som pennlinjer, ur design/handstil.json. Samma bokstäver som typsnittet Caveat, men ett streck i taget.
struct Hand: Sendable {
    struct Glyph: Sendable { let width: Double, strokes: [[Point]] }

    static let shared: Hand? = Bundle.main.url(forResource: "handstil", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? Hand($0) }

    let glyphs: [Character: Glyph]
    let space: Double
    /// Hur mycket två tecken ska närma sig varandra.
    let pairs: [String: Double]

    init(_ data: Data) throws {
        struct File: Decodable {
            struct Glyph: Decodable { let w: Double; let s: [[Double]] }
            let space: Double, glyphs: [String: Glyph], pairs: [String: Double]
        }
        let file = try JSONDecoder().decode(File.self, from: data)
        var glyphs: [Character: Glyph] = [:]
        for (name, glyph) in file.glyphs {
            guard name.count == 1, let sign = name.first, glyph.s.allSatisfy({ $0.count >= 4 && $0.count % 2 == 0 }) else { throw CocoaError(.fileReadCorruptFile) }
            glyphs[sign] = Glyph(width: glyph.w, strokes: glyph.s.map { line in stride(from: 0, to: line.count, by: 2).map { Point(x: line[$0], y: line[$0 + 1]) } })
        }
        (self.glyphs, space, pairs) = (glyphs, file.space, file.pairs)
    }
}

/// En text utlagd som pennstreck, i den ordning de skrivs.
struct Script {
    private(set) var strokes: [[Point]] = []
    let width: Double
    let height: Double
    /// Hur lång tid det tar att skriva texten.
    let time: Double
    /// De sista strecken, om texten slutar med punkterna som visar att något pågår.
    let dots: Int
    private let weight: Double
    private var ends: [Double] = []

    /// Nil om något tecken saknas i handstilen. Då får texten visas med typsnittet i stället.
    init?(_ text: String, size: Double, centered: Bool = true, dots: Bool = false, hand: Hand? = .shared) {
        guard let hand, !text.isEmpty else { return nil }
        let k = size / 1000
        // Bokstäverna lutar, så den sista når längre ut än sin egen bredd.
        let before = size * 0.08, after = size * 0.2
        var rows: [(strokes: [[Point]], width: Double)] = []
        for (n, row) in (text + (dots ? "…" : "")).components(separatedBy: "\n").enumerated() {
            var x = 0.0, last: Character?, out: [[Point]] = []
            let base = size * (0.92 + 0.98 * Double(n))
            for sign in row {
                if let last { x += (hand.pairs["\(last)\(sign)"] ?? 0) * k }
                last = sign
                if sign == " " { x += hand.space * k; continue }
                guard let glyph = hand.glyphs[sign] else { return nil }
                out += glyph.strokes.map { $0.map { Point(x: x + $0.x * k, y: base + $0.y * k) } }
                x += glyph.width * k
            }
            rows.append((out, x))
        }
        let widest = rows.map(\.width).max() ?? 0
        for row in rows {
            let shift = before + (centered ? (widest - row.width) / 2 : 0)
            strokes += row.strokes.map { $0.map { Point(x: $0.x + shift, y: $0.y) } }
        }
        width = widest + before + after
        height = size * (0.92 + 0.98 * Double(rows.count - 1) + 0.36)
        self.dots = dots ? hand.glyphs["…"]?.strokes.count ?? 0 : 0
        weight = 0.7 + size * 0.036
        var way = 0.0
        for line in strokes.dropLast(self.dots) {
            // Pennan lyfts en kort stund mellan strecken.
            way += zip(line, line.dropFirst()).reduce(size * 0.1) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
            ends.append(way)
        }
        time = min(2.6, 0.5 + 0.034 * way / size)
    }

    /// De fyllda formerna när `show` av texten är skriven, 0 till 1. Punkterna i slutet räknas inte in.
    func shapes(show: Double = 1) -> [[Point]] {
        let at = Ease.clamp(show) * (ends.last ?? 0)
        var from = 0.0, out: [[Point]] = []
        for (line, end) in zip(strokes, ends) {
            guard at > from else { break }
            out.append(shape(line, show: min(1, (at - from) / (end - from))))
            from = end
        }
        return out
    }

    /// Punkt nummer `n` i slutet, och hur stark den är så här många sekunder efter att texten blev klar. De skrivs en i taget och börjar sedan om.
    func dot(_ n: Int, after seconds: Double) -> (shape: [Point], opacity: Double) {
        let lap = max(0, seconds).truncatingRemainder(dividingBy: 2.6)
        let opacity = Ease.smooth((lap - 0.25 - 0.4 * Double(n)) / 0.2) * (1 - Ease.smooth((lap - 2.1) / 0.4))
        return (shape(strokes[strokes.count - dots + n], show: 1), opacity)
    }

    private func shape(_ line: [Point], show: Double) -> [Point] {
        // En prick är så kort att den behöver full tjocklek för att synas.
        let short = zip(line, line.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } < weight * 2.5
        return Pen.outline(line, show: show) { t in short ? weight * 1.35 : weight * (0.62 + 0.38 * Ease.smooth(t / 0.2) * Ease.smooth((1 - t) / 0.35)) }
    }
}
