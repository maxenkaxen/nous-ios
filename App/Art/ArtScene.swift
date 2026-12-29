import Foundation

/// Det som ritas, i ordning. Rena tal, så att proven kan jämföra dem med design/motor.js.
enum Ink {
    case glow(center: Point, radius: Double, opacity: Double)
    /// En fylld form: en linje eller en stjärna.
    case fill([Point], opacity: Double)
    case dot(center: Point, radius: Double, opacity: Double)
    case dashed(from: Point, to: Point, opacity: Double)
    case pearl(center: Point, radius: Double, opacity: Double)
}

/// En bildruta: ett motiv, eller omformningen mellan två.
struct ArtScene {
    var motif: Motif
    var frame: Frame
    var previous: (motif: Motif, frame: Frame, touch: Double?)?
    /// Hur långt omformningen har kommit, 0 till 1.
    var progress = 1.0
    /// Hur mycket av linjerna som har ritats upp, 0 till 1.
    var show = 1.0
    var moment = Moment()
    var opacity = 1.0
    var thickness = 1.45
    /// Hur mycket linjerna väntar på varandra när de ritas. Högt värde: ett streck i taget.
    var spread = 0.7
    /// Krumeluren blir motivets längsta linje, och de andra linjerna ritas till efter hand.
    var grows = false

    func shapes(from gallery: Gallery = .shared) -> [Ink] {
        guard let to = Pose(motif, in: frame, at: moment, from: gallery) else { return [] }
        let m = previous == nil ? 1 : Ease.clamp(progress), show = Ease.clamp(show)
        var from: Pose?
        if m < 1, let previous {
            from = Pose(previous.motif, in: previous.frame, at: Moment(time: moment.time, open: 1, touch: previous.touch), from: gallery)
        }
        var out: [Ink] = []
        if let from { out += Self.glow(from, 1 - m, opacity) }
        out += Self.glow(to, Ease.smooth(m) * Ease.smooth(show), opacity)
        if let from { out += Self.extras(from, opacity * (1 - m * 3)) }
        let lines = from.map { grows ? Line.mix($0.lines, Array(to.lines.prefix(1)), m) + to.lines.dropFirst() : Line.mix($0.lines, to.lines, m) } ?? to.lines
        for (i, line) in lines.enumerated() {
            let part = show >= 1 || (grows && i == 0) ? 1 : Ease.out(show * (1 + spread) - Double(i) / Double(lines.count) * spread)
            var line = line
            line.opacity *= opacity
            let points = line.ribbon(thickness: thickness, show: part)
            if !points.isEmpty { out.append(.fill(points, opacity: Ease.clamp(line.opacity))) }
        }
        out += Self.extras(to, opacity * Ease.clamp(m * 3 - 2) * Ease.smooth(show * 2 - 1))
        return out
    }

    private static func glow(_ pose: Pose, _ amount: Double, _ opacity: Double) -> [Ink] {
        let g = pose.motion.glow, a = g.opacity * amount * opacity, r = g.radius * pose.scale
        return a > 0 && r > 0 ? [.glow(center: pose.screen(g.x, g.y), radius: r, opacity: a)] : []
    }

    /// Gnista, stjärnor, prickar, passarens linje och pärlan.
    private static func extras(_ pose: Pose, _ a: Double) -> [Ink] {
        guard a > 0.01 else { return [] }
        let motion = pose.motion, k = pose.scale
        var out: [Ink] = motion.dots.map { .dot(center: pose.screen($0.x, $0.y), radius: max(0.9, $0.radius * k), opacity: a * $0.opacity) }
        out += motion.stars.map { .fill(star(pose.screen($0.x, $0.y), max(2.4, $0.radius * k)), opacity: a * $0.opacity) }
        if let s = motion.spark { out.append(.fill(star(pose.screen(s.x, s.y), 13 * s.opacity), opacity: a * s.opacity)) }
        if let d = motion.dashed { out.append(.dashed(from: pose.screen(d.from, d.y), to: pose.screen(d.to, d.y), opacity: a * 0.55)) }
        if let p = motion.pearl, p.radius > 0.5 { out.append(.pearl(center: pose.screen(p.x, p.y), radius: p.radius * k, opacity: a)) }
        return out
    }

    private static func star(_ c: Point, _ r: Double) -> [Point] {
        (0..<8).map { i in
            let a = Double(i) * .pi / 4, q = i % 2 == 1 ? r * 0.24 : r
            return Point(x: c.x + sin(a) * q, y: c.y - cos(a) * q)
        }
    }
}
