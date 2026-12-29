import SwiftUI

/// Pennans varv runt en yta. `show` går att animera, så att strecket ritar upp sig.
struct PenRing: Shape {
    var radius: Double
    var start = 0.4
    var weight = 2.0
    var seed = 0.0
    var show = 1.0

    var animatableData: Double {
        get { show }
        set { show = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(Pen.ring(width: rect.width, height: rect.height, radius: radius, start: start, weight: weight, seed: seed, show: show), at: rect.origin)
    }
}

/// En avdelare. Vågrät eller lodrät, efter ytans form.
struct PenLine: Shape {
    var weight = 1.3
    var show = 1.0

    var animatableData: Double {
        get { show }
        set { show = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let upright = rect.height > rect.width
        let points = Pen.wave(length: upright ? rect.height : rect.width, weight: weight, show: show)
        return Path(upright ? points.map { Point(x: $0.y, y: $0.x) } : points, at: CGPoint(x: upright ? rect.midX : rect.minX, y: upright ? rect.minY : rect.midY))
    }
}

struct SignShape: Shape {
    let sign: Sign

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for shape in sign.shapes { path.addPath(Path(shape, at: .zero)) }
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24)).offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// En av appens egna ikoner.
struct Icon: View {
    let sign: Sign
    var size = 22.0

    init(_ sign: Sign, size: Double = 22) {
        self.sign = sign
        self.size = size
    }

    var body: some View {
        SignShape(sign: sign).frame(width: size, height: size).accessibilityHidden(true)
    }
}

extension Path {
    init(_ points: [Point], at origin: CGPoint) {
        self.init()
        guard !points.isEmpty else { return }
        addLines(points.map { CGPoint(x: origin.x + $0.x, y: origin.y + $0.y) })
        closeSubpath()
    }
}

extension View {
    /// Penndrag runt vyn. Färgen ligger en aning vid sidan av strecket, som i ett gammalt tryck.
    func pen(_ radius: Double, fill: Color? = nil, start: Double = 0.4, weight: Double = 2, seed: Double = 0, show: Double = 1) -> some View {
        background {
            ZStack {
                if let fill { RoundedRectangle(cornerRadius: radius).fill(fill).offset(x: 3, y: 3) }
                PenRing(radius: radius, start: start, weight: weight, seed: seed, show: show).fill(Look.pen)
            }
            .accessibilityHidden(true)
        }
    }
}
