import Foundation

/// Penndraget: samma sorts linje som i teckningarna, runt bubblor, rutor och knappar. Bara räkning, inget ritas här.
enum Pen {
    /// Ett varv runt en rundad rektangel som går lite längre än ett helt och slutar strax utanför där det började.
    /// `start` är var pennan sätts ner, som del av varvet medsols från övre högra hörnet. `show` är hur mycket som har ritats.
    static func ring(width: Double, height: Double, radius: Double, start: Double, weight: Double, seed: Double = 0, show: Double = 1) -> [Point] {
        guard width > 1, height > 1, show > 0.01 else { return [] }
        let over = 0.1, r = min(radius, width / 2, height / 2)
        let turn = 2 * (width + height - 4 * r) + 2 * .pi * r
        let all = max(40, min(900, Int(turn * (1 + over) / 4)))
        let points = (0...all).map { i in
            let lap = Double(i) / Double(all) * (1 + over)
            let (p, normal) = edge(((start + lap).truncatingRemainder(dividingBy: 1)) * turn, width, height, r)
            let out = 3.2 * Ease.smooth((lap - 0.72) / (0.28 + over)) + 0.7 * sin(5.1 * lap * .pi + seed) * Ease.smooth(lap / 0.1)
            return Point(x: p.x + normal.x * out, y: p.y + normal.y * out)
        }
        return outline(points, show: show) { t in
            (0.35 + (weight - 0.35) * Ease.smooth(t / 0.14) * Ease.smooth((1 - t) / 0.3)) * (0.8 + 0.2 * sin(9 * t + seed))
        }
    }

    /// Samma form med färre punkter: de som ligger närmare än `slack` från en rak linje mellan grannarna tas bort.
    /// Dynamic Island får inte väga mer än ungefär två megabyte, annars tar iOS bort den.
    static func lean(_ points: [Point], slack: Double = 0.1) -> [Point] {
        guard points.count > 8 else { return points }
        var keep = Array(repeating: false, count: points.count)
        // Formen är sluten, så den delas på mitten först.
        let half = points.count / 2, last = points.count - 1
        (keep[0], keep[half], keep[last]) = (true, true, true)
        var spans = [(0, half), (half, last)]
        while let (a, b) = spans.popLast() {
            guard b - a > 1 else { continue }
            let p = points[a], q = points[b], dx = q.x - p.x, dy = q.y - p.y, long = (dx * dx + dy * dy).squareRoot()
            var far = 0.0, at = a
            for i in a + 1..<b {
                let x = points[i].x - p.x, y = points[i].y - p.y
                let off = long > 1e-6 ? abs(x * dy - y * dx) / long : (x * x + y * y).squareRoot()
                if off > far { (far, at) = (off, i) }
            }
            guard far > slack else { continue }
            keep[at] = true
            spans += [(a, at), (at, b)]
        }
        return zip(points, keep).filter(\.1).map(\.0)
    }

    /// En lätt vågig linje, som vattnet under snäckan.
    static func wave(length: Double, weight: Double = 1.3, show: Double = 1) -> [Point] {
        guard length > 4, show > 0.01 else { return [] }
        let n = max(12, min(200, Int(length / 5)))
        let points = (0...n).map { i in Point(x: length * Double(i) / Double(n), y: 1.1 * sin(5 * .pi * Double(i) / Double(n))) }
        return outline(points, show: show) { t in 0.2 + (weight - 0.2) * Ease.smooth(t / 0.2) * Ease.smooth((1 - t) / 0.5) }
    }

    /// Ett z, för den som sover.
    static func snooze(_ middle: Point, size: Double, weight: Double) -> [Point] {
        let r = size / 2, corners = [Point(x: -r, y: -r), Point(x: r, y: -r * 1.05), Point(x: -r, y: r), Point(x: r * 1.05, y: r * 0.95)]
        let points = zip(corners, corners.dropFirst()).flatMap { a, b in (0..<8).map { Point(x: middle.x + Ease.lerp(a.x, b.x, Double($0) / 8), y: middle.y + Ease.lerp(a.y, b.y, Double($0) / 8)) } } + [Point(x: middle.x + r * 1.05, y: middle.y + r * 0.95)]
        return outline(points) { t in 0.5 + (weight - 0.5) * Ease.smooth(t / 0.15) * Ease.smooth((1 - t) / 0.25) }
    }

    /// Ett moln med fem bulor, ett varv och lite till.
    static func cloud(_ middle: Point, width: Double, height: Double, weight: Double, show: Double = 1) -> [Point] {
        guard show > 0.01 else { return [] }
        let points = (0...90).map { i in
            let a = (0.6 + Double(i) / 90 * 2.1) * .pi, r = 0.8 + 0.2 * abs(sin(2.5 * a))
            return Point(x: middle.x + width / 2 * r * cos(a), y: middle.y + height / 2 * r * sin(a))
        }
        return outline(points, show: show) { t in 0.4 + (weight - 0.4) * Ease.smooth(t / 0.12) * Ease.smooth((1 - t) / 0.2) }
    }

    /// En stjärna med fyra uddar.
    static func star(_ c: Point, _ r: Double) -> [Point] {
        (0..<8).map { i in
            let a = Double(i) * .pi / 4, q = i % 2 == 1 ? r * 0.24 : r
            return Point(x: c.x + sin(a) * q, y: c.y - cos(a) * q)
        }
    }

    /// En linje mellan punkterna som en fylld form. `width` ger tjockleken på vägen från 0 till 1.
    static func outline(_ points: [Point], show: Double = 1, width: (Double) -> Double) -> [Point] {
        guard points.count > 1 else { return [] }
        let last = points.count - 1, n = min(last, max(1, Int(Double(last) * show)))
        var left: [Point] = [], right: [Point] = []
        for i in 0...n {
            let a = points[max(0, i - 1)], b = points[min(last, i + 1)], p = points[i]
            let dx = b.x - a.x, dy = b.y - a.y, length = max(hypot(dx, dy), 0.0001)
            var h = width(Double(i) / Double(last)) / 2
            if show < 1 { h *= Ease.clamp(Double(n - i) / 7) }
            left.append(Point(x: p.x - dy / length * h, y: p.y + dx / length * h))
            right.append(Point(x: p.x + dy / length * h, y: p.y - dx / length * h))
        }
        return left + right.reversed()
    }

    /// Platsen `s` punkter längs kanten, och riktningen rakt utåt.
    private static func edge(_ s: Double, _ w: Double, _ h: Double, _ r: Double) -> (Point, Point) {
        let bend = .pi * r / 2, corners = [(w - r, r), (w - r, h - r), (r, h - r), (r, r)], sides = [h - 2 * r, w - 2 * r, h - 2 * r, w - 2 * r]
        var left = s
        for i in 0..<4 {
            let (cx, cy) = corners[i], from = Double(i - 1) * .pi / 2
            if left <= bend, r > 0 {
                let a = from + left / r
                return (Point(x: cx + r * cos(a), y: cy + r * sin(a)), Point(x: cos(a), y: sin(a)))
            }
            left -= bend
            let a = from + .pi / 2
            if left <= sides[i] || i == 3 {
                let along = min(left, sides[i])
                return (Point(x: cx + r * cos(a) - along * sin(a), y: cy + r * sin(a) + along * cos(a)), Point(x: cos(a), y: sin(a)))
            }
            left -= sides[i]
        }
        return (Point(x: w - r, y: 0), Point(x: 0, y: -1))
    }
}

/// Appens egna ikoner, ritade i en ruta på 24 × 24 med samma penna.
enum Sign: CaseIterable {
    case menu, new, plus, up, down, stop, lantern, copy, copied, redo, next, close, search, code, warning, file, choose, camera, back, clock, memory, trash, play, dream

    var lines: [[Point]] {
        func p(_ xy: [Double]) -> [Point] { stride(from: 0, to: xy.count - 1, by: 2).map { Point(x: xy[$0], y: xy[$0 + 1]) } }
        func arc(_ x: Double, _ y: Double, _ r: Double, _ a: Double, _ b: Double) -> [Point] {
            (0...24).map { k in let v = (a + (b - a) * Double(k) / 24) * .pi / 180; return Point(x: x + r * cos(v), y: y + r * sin(v)) }
        }
        func wave(_ a: Double, _ b: Double, _ y: Double, _ h: Double) -> [Point] {
            (0...24).map { k in Point(x: a + (b - a) * Double(k) / 24, y: y + h * sin(2 * .pi * Double(k) / 24)) }
        }
        switch self {
        case .menu: return [wave(3, 21, 6.5, 0.8), wave(3, 17, 12.2, -0.8), wave(3, 20, 18, 0.8)]
        case .new: return [p([19, 13, 18.6, 20, 5, 20.4, 4.4, 6, 11, 5.4]), p([9.5, 14.8, 10.2, 11.8, 19, 3.2, 21, 5.2, 12.4, 14, 9.5, 14.8])]
        case .plus: return [p([12, 4, 12.2, 20]), p([4, 12.2, 20, 12])]
        case .up: return [p([12, 20, 12.1, 4.4]), p([5.6, 11, 12, 4.2, 18.6, 11])]
        case .down: return [p([12, 4, 12.1, 19.6]), p([5.6, 13, 12, 19.8, 18.6, 13])]
        case .stop: return [p([7, 7, 17, 6.8, 17.2, 17, 6.8, 17.2, 7, 6.6])]
        case .lantern: return [arc(12, 8, 6.2, 180, 360), p([6.6, 8.4, 17.4, 8.4]), p([8, 8.6, 7.4, 19.6]), p([16, 8.6, 16.6, 19.6]), p([5.8, 20.2, 18.2, 20.2]), p([12, 11.2, 10.4, 15, 12, 17.2, 13.6, 15, 12, 11.2])]
        case .copy: return [p([9, 9, 20, 8.8, 20.2, 20, 8.8, 20.2, 9, 8.6]), p([5.6, 15.4, 4, 15.2, 4, 4, 15.2, 4, 15.4, 5.8])]
        case .copied: return [p([4.6, 12.6, 9.8, 18, 19.6, 6.2])]
        case .redo: return [arc(12, 12.6, 7.6, -60, 230), p([12.4, 2.6, 16.4, 6, 12.2, 8.8])]
        case .next: return [p([9, 5, 15.6, 12, 9, 19])]
        case .close: return [p([5.6, 5.8, 18.4, 18.2]), p([18.4, 5.6, 5.6, 18.4])]
        case .search: return [arc(10.4, 10.4, 6.4, 40, 400), p([15.2, 15.4, 20.6, 20.8])]
        case .code: return [p([8, 6, 2.6, 12, 8, 18]), p([16, 6, 21.4, 12, 16, 18]), p([13.8, 4.4, 10.2, 19.6])]
        case .warning: return [arc(12, 12, 8.6, -80, 285), p([12, 7.2, 12.1, 13.4]), p([11.9, 16.3, 12.1, 17.3])]
        case .file: return [p([6, 3.6, 14.6, 3.4, 18.6, 7.6, 18.4, 20.6, 5.8, 20.4, 6, 3.2]), p([9, 11.2, 15.4, 11]), p([9, 15.4, 14.2, 15.2])]
        case .camera: return [p([4, 7.6, 8, 7.4, 9.8, 4.6, 14.4, 4.6, 16, 7.4, 20.2, 7.6, 20.4, 19.4, 3.8, 19.6, 4, 7.2]), arc(12.1, 13.2, 3.7, -70, 300)]
        case .back: return [p([15, 5, 8.4, 12, 15, 19])]
        case .clock: return [arc(12, 12, 8.4, -80, 285), p([12, 7, 12.1, 12.3, 15.6, 14])]
        case .memory: return [p([6, 4, 18, 3.8, 18.2, 20.4, 12, 15.8, 5.8, 20.4, 6, 3.6])]
        case .trash: return [p([4.6, 7, 19.6, 6.8]), p([9.2, 6.6, 9.8, 3.8, 14.4, 3.8, 15, 6.6]), p([6.4, 7.2, 7.6, 20.2, 16.6, 20.2, 17.8, 7])]
        case .dream:
            let cloud = (0...40).map { i in
                let a = (0.62 + Double(i) / 40 * 2.04) * .pi, r = 0.82 + 0.18 * abs(sin(2.5 * a))
                return Point(x: 12.6 + 9 * r * cos(a), y: 9.4 + 6.6 * r * sin(a))
            }
            return [cloud, arc(7.2, 18.2, 1.5, 0, 350), arc(3.8, 21, 0.7, 0, 350)]
        case .play: return [p([7.6, 5, 18.6, 12, 7.8, 19.2, 7.6, 4.6])]
        case .choose: return [p([7.4, 9.4, 12, 4.4, 16.6, 9.4]), p([7.4, 14.6, 12, 19.6, 16.6, 14.6])]
        }
    }

    /// Fyllda former, en per linje.
    var shapes: [[Point]] {
        lines.map { line in
            let points = Self.even(line)
            return Pen.outline(points) { t in 1 + 0.9 * Ease.smooth(t / 0.18) * Ease.smooth((1 - t) / 0.3) }
        }
    }

    /// Lägger punkterna tätt, så att tjockleken kan ändras mjukt mellan hörnen.
    private static func even(_ line: [Point]) -> [Point] {
        var out = [line[0]]
        for (a, b) in zip(line, line.dropFirst()) {
            let n = max(1, Int((hypot(b.x - a.x, b.y - a.y) / 1.2).rounded()))
            for k in 1...n { let t = Double(k) / Double(n); out.append(Point(x: Ease.lerp(a.x, b.x, t), y: Ease.lerp(a.y, b.y, t))) }
        }
        return out
    }
}
