import SwiftUI

/// Prickarna i ett litet klot, som i chatten medan svaret dröjer (`Dots` i `web/lib/delar.js`). `turn` är ett varv från 0 till 1.
/// Ön kan inte tona prickar var för sig utan att väga för mycket. Därför syns ljuset som vandrar på storleken i stället.
struct Swarm: Shape {
    static let name = "prickar"
    var turn = 0.0

    func path(in area: CGRect) -> Path {
        var path = Path()
        let size = min(area.width, area.height), wide = size * 0.4, count = 14, angle = turn * 2 * .pi
        for n in 0..<count {
            let y = 1 - 2 * (Double(n) + 0.5) / Double(count), round = (1 - y * y).squareRoot(), at = Double(n) * .pi * (3 - 5.0.squareRoot())
            // Klotet vrider sig ett varv, och ljuset går två varv under tiden.
            let x = round * cos(at + angle), z = round * sin(at + angle), lit = max(0, x * cos(2 * angle) + z * sin(2 * angle) + y * 0.3)
            let radius = size * (0.026 + 0.014 * (z + 1) + 0.05 * lit * lit)
            path.addEllipse(in: CGRect(x: area.midX + x * wide - radius, y: area.midY + y * wide - radius, width: 2 * radius, height: 2 * radius))
        }
        return path
    }
}
