import Foundation

/// Djuren som bottarna och hjälparna ritas som. Linjerna finns i design/djur.json.
enum Animal: String, CaseIterable, Codable, Hashable, Sendable {
    case uggla, rav, hare, snigel, bi, katt, bjorn, val

    var name: String {
        switch self {
        case .uggla: "Uggla"
        case .rav: "Räv"
        case .hare: "Hare"
        case .snigel: "Snigel"
        case .bi: "Bi"
        case .katt: "Katt"
        case .bjorn: "Björn"
        case .val: "Val"
        }
    }
}

/// Vart ögonen tittar: -1 till 1 åt varje håll, eller slutna.
struct Gaze: Equatable, Hashable, Sendable {
    var x = 0.0, y = 0.0, shut = false

    enum Mood: Hashable, Sendable { case working, awake, asking, asleep }

    static func rest(_ mood: Mood) -> Gaze {
        switch mood {
        case .working: Gaze(y: 0.6)
        case .awake: Gaze()
        case .asking: Gaze(y: -0.3)
        case .asleep: Gaze(shut: true)
        }
    }

    /// Ögonen vid en viss tid. `seed` gör att två djur bredvid varandra inte blinkar samtidigt.
    static func at(_ time: Double, _ mood: Mood, seed: Double = 0) -> Gaze {
        guard mood != .asleep else { return rest(.asleep) }
        let t = time + seed * 1.37
        var gaze = rest(mood)
        gaze.shut = cycle(t, 4.3) < 0.13 || (cycle(t, 17.2) > 4.62 && cycle(t, 17.2) < 4.75)
        if mood == .working {
            // Läser: rad efter rad, och tittar upp ibland.
            let lap = cycle(t, 6.4)
            if lap > 5.4 { return Gaze(x: 0.1, y: -0.7, shut: gaze.shut) }
            let row = cycle(lap, 1.8)
            gaze.x = row < 1.5 ? -0.9 + 1.8 * Ease.smooth(row / 1.5) : 0.9 - 1.8 * Ease.smooth((row - 1.5) / 0.3)
            gaze.y = 0.35 + 0.2 * (lap / 1.8).rounded(.down)
        } else {
            // Ser sig om lite då och då.
            let lap = cycle(t, 7.1), side = Int(t / 7.1) % 2 == 0 ? 1.0 : -1.0
            gaze.x = side * 0.8 * Ease.smooth((lap - 4.6) / 0.25) * Ease.smooth((6.2 - lap) / 0.25)
        }
        return gaze
    }

    private static func cycle(_ x: Double, _ length: Double) -> Double { x.truncatingRemainder(dividingBy: length) }
}

/// Linjerna i ett djur, i en ruta på 100 gånger 100.
struct Beast: Decodable, Sendable {
    struct Stroke: Decodable, Sendable { let w: Double, p: [Double] }
    struct Dot: Equatable, Sendable { let x, y, radius: Double }

    let lines: [Stroke]
    /// Ögonen, öppna och slutna.
    let open: [Stroke]
    let shut: [Stroke]
    /// x, y och radie.
    let dots: [[Double]]
    /// x, y, radie och hur långt pupillen kan flytta sig åt sidan och nedåt.
    let pupils: [[Double]]

    static let all: [Animal: Beast] = Bundle.main.url(forResource: "djur", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? read($0) } ?? [:]

    static func read(_ data: Data) throws -> [Animal: Beast] {
        var out: [Animal: Beast] = [:]
        for (name, beast) in try JSONDecoder().decode([String: Beast].self, from: data) {
            guard let animal = Animal(rawValue: name) else { continue }
            guard (beast.lines + beast.open + beast.shut).allSatisfy({ $0.p.count >= 4 && $0.p.count % 2 == 0 }), beast.dots.allSatisfy({ $0.count == 3 }), beast.pupils.allSatisfy({ $0.count == 5 }) else { throw CocoaError(.fileReadCorruptFile) }
            out[animal] = beast
        }
        return out
    }

    /// Allt utom ögonen. `show` är hur mycket som har ritats: ett streck i taget, 0 till 1.
    func body(size: Double, weight: Double, show: Double = 1) -> [[Point]] {
        lines.enumerated().compactMap { n, line in
            let part = show >= 1 ? 1 : Ease.out(show * 1.9 - Double(n) / Double(lines.count) * 0.9)
            return part > 0.02 ? Self.outline(line, size, weight, part) : nil
        }
    }

    func eyes(size: Double, weight: Double, gaze: Gaze) -> [[Point]] { (gaze.shut ? shut : open).map { Self.outline($0, size, weight, 1) } }

    /// Nosen, och pupillerna när ögonen är öppna.
    func dots(size: Double, gaze: Gaze) -> [Dot] {
        let k = size / 100
        return dots.map { Dot(x: $0[0] * k, y: $0[1] * k, radius: max(0.9, $0[2] * k)) } + (gaze.shut ? [] : pupils.map {
            Dot(x: ($0[0] + gaze.x * $0[3]) * k, y: ($0[1] + gaze.y * $0[4]) * k, radius: max(0.9, $0[2] * k))
        })
    }

    private static func outline(_ line: Stroke, _ size: Double, _ weight: Double, _ show: Double) -> [Point] {
        let k = size / 100, thick = line.w * weight
        let points = stride(from: 0, to: line.p.count, by: 2).map { Point(x: line.p[$0] * k, y: line.p[$0 + 1] * k) }
        return Pen.outline(points, show: show) { t in 0.5 + (thick - 0.5) * Ease.smooth(t / 0.12) * Ease.smooth((1 - t) / 0.2) }
    }
}
