import Foundation

/// Var en teckning ligger på skärmen: mitten och bredden, i skärmens punkter.
struct Frame: Sendable, Equatable {
    var x, y, width: Double
}

/// En linje i skärmens punkter.
struct Line {
    var points: [Point]
    var width, start, end, opacity: Double
}

/// Ett motiv vid en viss tid.
struct Pose {
    let motion: Motion
    let lines: [Line]
    let scale: Double
    private let origin: Point

    init?(_ motif: Motif, in frame: Frame, at now: Moment, from gallery: Gallery = .shared) {
        guard let drawing = gallery.drawings[motif] else { return nil }
        let k = frame.width / drawing.width
        let ox = frame.x - drawing.middle.x * k, oy = frame.y - drawing.middle.y * k
        let motion = motif.motion(now)
        self.motion = motion
        scale = k
        origin = Point(x: ox, y: oy)
        lines = drawing.strokes.map { s in
            let points = s.points.indices.map { i in
                let q = motion.place(s, s.points[i].x, s.points[i].y, i)
                return Point(x: ox + q.x * k, y: oy + q.y * k)
            }
            return Line(points: points, width: s.width / 4.7, start: s.start, end: s.end, opacity: motion.fade(s))
        }
    }

    func screen(_ x: Double, _ y: Double) -> Point { Point(x: origin.x + x * scale, y: origin.y + y * scale) }
}

extension Line {
    /// Linjen som en fylld form som smalnar av i ändarna. `show` är hur stor del som har ritats. Tom om inget syns.
    func ribbon(thickness: Double, show: Double) -> [Point] {
        let all = Gallery.pointCount
        guard show > 0.02, opacity > 0.01, points.count == all else { return [] }
        let n = min(all, max(2, Int((Double(all) * show).rounded())))
        var left: [Point] = [], right: [Point] = []
        left.reserveCapacity(2 * n)
        right.reserveCapacity(n)
        for i in 0..<n {
            let a = points[max(0, i - 1)], b = points[min(all - 1, i + 1)], p = points[i]
            let dx = b.x - a.x, dy = b.y - a.y, length = hypot(dx, dy), d = length == 0 ? 1 : length
            let u = Double(i) / Double(all - 1)
            var h = min(pow(Ease.clamp(u / start), 0.7), pow(Ease.clamp((1 - u) / end), 0.7)) * (0.86 + 0.14 * sin(u * .pi * 3))
            if show < 1 { h = min(h, pow(Ease.clamp(Double(n - 1 - i) / 7), 0.7)) }
            h = h * width * thickness / 2 + 0.14
            left.append(Point(x: p.x - dy / d * h, y: p.y + dx / d * h))
            right.append(Point(x: p.x + dy / d * h, y: p.y - dx / d * h))
        }
        return left + right.reversed()
    }

    /// Formar om ett motiv till nästa: längsta linjen blir längsta linjen, och linjer som blir över krymper in.
    static func mix(_ from: [Line], _ to: [Line], _ m: Double) -> [Line] {
        let n = max(from.count, to.count), all = Gallery.pointCount
        return (0..<n).compactMap { i in
            let e = Ease.smooth(m * 1.35 - Double(i) / Double(n) * 0.35)
            let a = i < from.count ? from[i] : nil, b = i < to.count ? to[i] : nil
            if let a, let b {
                let flip = distance(a.points[0], b.points[0]) > distance(a.points[0], b.points[all - 1])
                let points = (0..<all).map { j in
                    let r = flip ? a.points[all - 1 - j] : a.points[j], q = b.points[j], dx = q.x - r.x, dy = q.y - r.y
                    let s = sin(e * .pi) * sin(Double(j) / Double(all - 1) * .pi) * 0.22 * (i % 2 == 1 ? 1 : -1)
                    return Point(x: Ease.lerp(r.x, q.x, e) - dy * s, y: Ease.lerp(r.y, q.y, e) + dx * s)
                }
                return Line(points: points, width: Ease.lerp(a.width, b.width, e), start: Ease.lerp(a.start, b.start, e), end: Ease.lerp(a.end, b.end, e), opacity: Ease.lerp(a.opacity, b.opacity, e))
            }
            let others = a == nil ? from : to
            guard var line = a ?? b, !others.isEmpty else { return a ?? b }
            let g = a == nil ? 1 - e : e, home = others[i % others.count].points[all / 2]
            line.points = line.points.map { Point(x: Ease.lerp($0.x, home.x, g), y: Ease.lerp($0.y, home.y, g)) }
            line.opacity *= 1 - g
            return line
        }
    }

    private static func distance(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }
}
