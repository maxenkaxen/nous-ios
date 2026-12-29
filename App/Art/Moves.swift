import Foundation

/// Rörelserna ur design/motor.js, formel för formel. Vinklar i radianer, tider i sekunder, mått i motivets egna punkter.
struct Moment: Sendable, Equatable {
    var time = 1.0
    /// Hur öppen snäckan är, 0 till 1. Nil är helt öppen.
    var open: Double?
    /// Hur nära fingrarna är, 0 till 1. Nil låter dem mötas av sig själva då och då.
    var touch: Double?
}

struct Dot: Sendable { var x, y, radius, opacity: Double }

/// Hur ett motiv ser ut just nu: var varje punkt hamnar, och det som inte är linjer.
struct Motion {
    var glow: Dot
    var spark: Dot?
    var dots: [Dot] = []
    var stars: [Dot] = []
    /// Passarens prickade linje: från x, till x, y.
    var dashed: (from: Double, to: Double, y: Double)?
    var pearl: Dot?
    var place: (Stroke, Double, Double, Int) -> Point
    var fade: (Stroke) -> Double = { _ in 1 }
}

enum Ease {
    static func clamp(_ x: Double, _ low: Double = 0, _ high: Double = 1) -> Double { min(high, max(low, x)) }
    static func smooth(_ x: Double) -> Double { let x = clamp(x); return x * x * (3 - 2 * x) }
    static func out(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }
    static func lerp(_ a: Double, _ b: Double, _ m: Double) -> Double { a + (b - a) * m }
}

private func turn(_ x: Double, _ y: Double, around cx: Double, _ cy: Double, by angle: Double) -> Point {
    let c = cos(angle), s = sin(angle), u = x - cx, v = y - cy
    return Point(x: cx + u * c - v * s, y: cy + u * s + v * c)
}

/// Resten efter division, för tider som går runt.
private func cycle(_ x: Double, _ length: Double) -> Double { x.truncatingRemainder(dividingBy: length) }

extension Motif {
    func motion(_ now: Moment) -> Motion {
        switch self {
        case .hands: Self.hands(now)
        case .think: Self.think(now)
        case .lant: Self.lantern(now)
        case .comp: Self.compass(now)
        case .icar: Self.icarus(now)
        case .shell: Self.shell(now)
        case .doodle: Self.doodle(now)
        }
    }

    private static func hands(_ now: Moment) -> Motion {
        let t = now.time, c = cycle(t, 7)
        let auto = Ease.smooth((c - 2) / 1.3) * (1 - Ease.smooth((c - 4) / 1.5))
        let k = now.touch ?? auto, idle = sin(t * 1.1) * (1 - k)
        return Motion(
            glow: Dot(x: 733, y: 632, radius: 120 + 60 * k, opacity: 0.55 + 0.45 * k),
            spark: k > 0.9 ? Dot(x: 733, y: 632, radius: 0, opacity: (k - 0.9) * 10) : nil,
            place: { s, x, y, _ in
                let left = s.group == "l", w = Ease.smooth(left ? (x - 212) / 480 : (1252 - x) / 480), d = left ? 1.0 : -1.0
                return Point(x: x + d * w * (-7 + 21 * k + 3 * idle), y: y - d * w * (12 * k - 3 + 2.5 * idle))
            })
    }

    private static func think(_ now: Moment) -> Motion {
        let t = now.time, b = sin(t * 1.4), nod = 0.05 * sin(t * 0.8) + 0.015 * sin(t * 2.1), c = cycle(t, 3.2)
        let tap = max(0, sin(Ease.clamp((c - 0.4) / 0.36) * .pi)) + max(0, sin(Ease.clamp((c - 0.95) / 0.36) * .pi))
        let dots = (0..<4).map { i in
            let p = cycle(t / 3.4 + Double(i) / 4, 1)
            return Dot(x: 712 + sin(p * 5 + Double(i) * 2) * 26, y: 84 - p * 120, radius: 3.5 + 4 * (1 - p), opacity: sin(p * .pi))
        }
        return Motion(
            glow: Dot(x: 705, y: 170, radius: 150, opacity: 0.6 + 0.4 * sin(t * 1.4)),
            dots: dots,
            place: { s, x, y, _ in
                if s.group == "rock" { return Point(x: x, y: y) }
                let up = Ease.smooth((640 - y) / 420)
                var p = Point(x: x + (x - 600) * 0.018 * b * up, y: y - 6 * b * up)
                let h = Ease.smooth((330 - p.y) / 110)
                if h > 0 { p = turn(p.x, p.y, around: 640, 300, by: nod * h) }
                if s.group == "far" { p = turn(p.x, p.y, around: 712, 752, by: 0.13 * tap * Ease.smooth((p.y - 750) / 60)) }
                return p
            })
    }

    /// Pennan som drar öglor medan den väntar. `open` är hur öppna öglorna är: vid 0 är linjen rak.
    private static func doodle(_ now: Moment) -> Motion {
        let t = now.time, size = 13 * Ease.smooth(now.open ?? 1)
        return Motion(
            glow: Dot(x: 0, y: 0, radius: 34, opacity: 0.6),
            place: { _, _, _, i in
                let u = Double(i) / Double(Gallery.pointCount - 1), a = 2 * .pi * 3 * u - t * 5
                let r = size * Ease.smooth(u / 0.22) * Ease.smooth((1 - u) / 0.3)
                return Point(x: -46 + 92 * u - r * sin(a), y: -r * cos(a) + 3 * sin(4 * u + t))
            })
    }

    private static let found: [(Double, Double)] = [(684, 742), (700, 860), (930, 900), (712, 660), (900, 860), (668, 806), (880, 930), (742, 926), (962, 850)]

    private static func lantern(_ now: Moment) -> Motion {
        let t = now.time, sx = 26 * sin(t * 0.9), sy = 7 * sin(t * 1.8), a = -0.15 * cos(t * 0.9 - 0.5) + 0.02 * sin(t * 3.1)
        let px = 800 + sx, py = 594 + sy, light = turn(px, py + 212, around: px, py, by: a)
        let flicker = 1 + 0.05 * sin(t * 11) + 0.04 * sin(t * 17.3)
        return Motion(
            glow: Dot(x: light.x, y: light.y, radius: 175 * flicker, opacity: 1),
            stars: found.enumerated().map { i, spot in
                let d = hypot(spot.0 - light.x, spot.1 - light.y)
                return Dot(x: spot.0, y: spot.1, radius: 7 + Double(i % 3) * 2, opacity: exp(-pow(d / 118, 4)) * (0.65 + 0.35 * sin(t * 3 + Double(i) * 2)))
            },
            place: { s, x, y, _ in
                var x = x, y = y
                if s.group == "hand" { let w = Ease.smooth((1330 - x) / 420); return Point(x: x + sx * w, y: y + sy * w) }
                if s.group == "flame" {
                    let h = Ease.clamp((830 - y) / 46)
                    x += h * h * (4 * sin(t * 7) + 2.5 * sin(t * 12.7))
                    y -= h * 5 * sin(t * 9.3)
                }
                return turn(x + sx, y + sy, around: px, py, by: a)
            })
    }

    private static func compass(_ now: Moment) -> Motion {
        let t = now.time, c = 0.5 - 0.5 * cos(t * 1.25), d = 0.24 * c, half = 0.823 - d
        let dy = 912 - 320 * cos(half) - 694, sw = 5 * sin(t * 0.62), foot = 320 * sin(half)
        return Motion(
            glow: Dot(x: 614 + sw, y: 694 + dy, radius: 130, opacity: 0.65 + 0.35 * c),
            dashed: (612 + sw - foot, 612 + sw + foot, 926),
            place: { s, x, y, _ in
                switch s.group {
                case "arc": return Point(x: x, y: y)
                case "ray":
                    let r = hypot(x - 615, y - 350), k = 1 + 0.05 * sin(t * 2.4 - Double(s.index) * 0.7) * ((r - 200) / 46)
                    return Point(x: 615 + (x - 615) * k, y: 350 + (y - 350) * k)
                case "legl", "legr":
                    let q = turn(x, y, around: 612, 694, by: s.group == "legl" ? -d : d)
                    return Point(x: q.x + sw, y: q.y + dy)
                default:
                    let w = Ease.smooth((y - 372) / 230)
                    return Point(x: x + sw * w, y: y + dy * w)
                }
            })
    }

    /// Fjädrarna: när i fallet de är, var de tecknats och var de faller.
    private static let feathers: [(phase: Double, x: Double, y: Double, fall: Double)] = [(0.45, 466, 262, 452), (0.8, 430, 444, 420), (0.12, 590, 160, 566)]

    private static func feather(_ s: Stroke) -> Int? {
        guard s.group.count == 2, s.group.first == "f", let n = s.group.last?.wholeNumberValue, feathers.indices.contains(n) else { return nil }
        return n
    }

    private static func icarus(_ now: Moment) -> Motion {
        let t = now.time, bob = 4 * sin(t * 1.2)
        let ripple = { (s: Stroke) in cycle(t * 0.3 + Double(s.index) / 3, 1) }
        let falling = { (n: Int) in cycle(t / 8 + feathers[n].phase, 1) }
        return Motion(
            glow: Dot(x: 740, y: 520, radius: 170, opacity: 0.5),
            place: { s, x, y, i in
                if s.group == "wave" { return Point(x: x + drift(t, s.index), y: y + 2 * sin(t * 1.3 + x * 0.02)) }
                if s.group == "rip" { let k = 0.55 + 0.75 * ripple(s); return Point(x: 712 + (x - 712) * k, y: 528 + (y - 528) * k) }
                if let n = feather(s) {
                    let f = feathers[n], p = falling(n), q = turn(x, y, around: f.x, f.y, by: 0.5 * sin(p * 4 * .pi + Double(n)))
                    return Point(x: q.x + f.fall - f.x + 34 * sin(p * 4 * .pi), y: q.y + 120 + p * 360 - f.y)
                }
                let u = Double(i) / Double(Gallery.pointCount - 1), far = Ease.smooth((u - 0.17) / 0.1) * (1 - Ease.smooth((u - 0.74) / 0.1))
                let one = s.group == "leg1", kick = 0.13 * sin(t * 3 + (one ? 0 : 2.2)) + 0.03
                let q = turn(x, y, around: one ? 676 : 812, one ? 388 : 420, by: kick * far)
                return Point(x: q.x, y: q.y + bob * (one ? 1 : -1))
            },
            fade: { s in
                if s.group == "rip" { return sin(ripple(s) * .pi) }
                if let n = feather(s) { return Ease.clamp(sin(falling(n) * .pi) * 2.6) }
                return 1
            })
    }

    private static func shell(_ now: Moment) -> Motion {
        let t = now.time, open = Ease.clamp(now.open ?? 1)
        // Öppnar sig lite för långt och sätter sig sedan.
        let e = open < 1 ? 1 + 2.2 * pow(open - 1, 3) + 1.2 * pow(open - 1, 2) : 1
        let f = Ease.lerp(0.1, 1, e) - 0.05 * (0.5 - 0.5 * cos(t * 1.2)) * open
        return Motion(
            glow: Dot(x: 500, y: 500, radius: 190 * (0.5 + 0.5 * open), opacity: 0.6 + 0.4 * sin(t * 1.2)),
            pearl: Dot(x: 500, y: 548 + 2 * sin(t * 1.2), radius: 17 * Ease.smooth((open - 0.45) / 0.4), opacity: 1),
            place: { s, x, y, _ in
                if s.group == "wave" { return Point(x: x + drift(t, s.index), y: y + 2.5 * sin(t * 1.4 + x * 0.018)) }
                if s.group == "base" { return Point(x: x, y: y) }
                let a = atan2(y - 600, (x - 500) / 1.18) + .pi / 2, r = hypot((x - 500) / 1.18, y - 600)
                let angle = a * f - .pi / 2, k = r * (0.86 + 0.14 * f)
                return Point(x: 500 + 1.18 * k * cos(angle), y: 600 + k * sin(angle))
            })
    }

    private static func drift(_ t: Double, _ i: Int) -> Double { 12 * sin(t * 0.8 + Double(i) * 1.7) }
}
