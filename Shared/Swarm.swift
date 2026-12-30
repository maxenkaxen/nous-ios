import SwiftUI

/// Prickarna i ett litet klot, som i chatten medan svaret dröjer (`Dots` i `web/lib/delar.js`). `turn` går från 0 till 1, och sedan börjar det om utan skarv.
/// Ön kan inte tona prickar var för sig utan att väga för mycket. Därför syns ljuset som vandrar på storleken i stället.
struct Swarm: Shape {
    static let name = "prickar"
    var turn = 0.0

    func path(in area: CGRect) -> Path {
        var path = Path()
        let size = min(area.width, area.height), wide = size * 0.4, light = turn * 2 * .pi
        for (ring, twist) in [0.0, 0.9, 1.75, 0.45, 1.3].enumerated() {
            let y = 0.86 - 0.43 * Double(ring), round = (1 - y * y).squareRoot()
            for n in 0..<3 {
                // Varje ring är likadan efter ett tredjedels varv, så klotet behöver bara vrida sig så långt innan det börjar om.
                let at = twist + (Double(n) + turn) * 2 / 3 * .pi, x = round * cos(at), z = round * sin(at)
                let lit = max(0, x * cos(light) + z * sin(light) + y * 0.3), radius = size * (0.026 + 0.014 * (z + 1) + 0.05 * lit * lit)
                // Klotet lutar lite, så att ringarna inte syns som rader.
                let across = area.midX + (x * 0.92 - y * 0.39) * wide, down = area.midY + (x * 0.39 + y * 0.92) * wide
                path.addEllipse(in: CGRect(x: across - radius, y: down - radius, width: 2 * radius, height: 2 * radius))
            }
        }
        return path
    }
}
