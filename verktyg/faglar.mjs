// Gör om fåglarna i web/lib/former.js till Shared/Birds.swift, så att Dynamic Island ritar precis samma figurer.
// Kör: node verktyg/faglar.mjs
import { writeFile } from 'node:fs/promises'
import { FAGLAR } from '../web/lib/former.js'

/** Bara M, L, C och Z med fasta mått. Bågarna i ögonen är halva cirklar och blir två kurvor var. */
function plain(d) {
  const out = [], all = d.match(/[MLHVCAZmlhvcaz]|-?(?:\d+\.?\d*|\.\d+)/g), say = (c, ...n) => out.push(c + n.map(v => Number(v.toFixed(3))).join(' '))
  let i = 0, x = 0, y = 0, x0 = 0, y0 = 0, c = ''
  const num = () => Number(all[i++])
  while (i < all.length) {
    if (/[a-z]/i.test(all[i])) c = all[i++]
    const rel = c === c.toLowerCase(), bx = rel ? x : 0, by = rel ? y : 0
    if (/z/i.test(c)) { say('Z'); x = x0; y = y0; continue }
    if (/m/i.test(c)) { x = x0 = bx + num(); y = y0 = by + num(); say('M', x, y); c = rel ? 'l' : 'L' }
    else if (/l/i.test(c)) { x = bx + num(); y = by + num(); say('L', x, y) }
    else if (/h/i.test(c)) { x = bx + num(); say('L', x, y) }
    else if (/v/i.test(c)) { y = by + num(); say('L', x, y) }
    else if (/c/i.test(c)) { const p = [bx + num(), by + num(), bx + num(), by + num(), bx + num(), by + num()]; say('C', ...p); [x, y] = p.slice(4) }
    else if (/a/i.test(c)) {
      const r = num(); num(); num(); num(); const turn = num() ? 1 : -1, ex = bx + num(), ey = by + num()
      if (Math.abs(Math.hypot(ex - x, ey - y) - 2 * r) > .01) throw new Error('bara halva cirklar')
      const mx = (x + ex) / 2, my = (y + ey) / 2, ux = x - mx, uy = y - my, vx = -uy * turn, vy = ux * turn, k = .5523
      say('C', x + vx * k, y + vy * k, mx + vx + ux * k, my + vy + uy * k, mx + vx, my + vy)
      say('C', mx + vx - ux * k, my + vy - uy * k, ex + vx * k, ey + vy * k, ex, ey); x = ex; y = ey
    }
  }
  return out.join('')
}
await writeFile(new URL('../Shared/Birds.swift', import.meta.url), `import SwiftUI

// Skapad av verktyg/faglar.mjs ur web/lib/former.js. Ändra där i stället.

/// En stilla fågel, för Dynamic Island och låsskärmen där webbsidan inte får rita.
struct Bird: Shape {
    let name: String

    static let all: [String: String] = [
${Object.entries(FAGLAR).map(([name, d]) => `        "${name}": "${plain(d)}"`).join(',\n')}
    ]

    func path(in rect: CGRect) -> Path {
        // Korpen är bredare och ritad i en egen ruta, som i designen.
        let korp = Self.all[name] == nil || name == "korp", box = korp ? CGSize(width: 32, height: 24) : CGSize(width: 48, height: 48)
        let scale = min(rect.width / box.width, rect.height / box.height), left = rect.midX - box.width * scale / 2, top = rect.midY - box.height * scale / 2
        return Self.read(Self.all[name] ?? Self.all["korp"]!).applying(CGAffineTransform(translationX: left, y: top).scaledBy(x: scale, y: scale))
    }

    /// M, L, C och Z med fasta mått.
    static func read(_ text: String) -> Path {
        var path = Path()
        var rest = text[...]
        while let kind = rest.popFirst() {
            let end = rest.firstIndex(where: \\.isLetter) ?? rest.endIndex, n = rest[..<end].split(separator: " ").compactMap { Double($0) }
            rest = rest[end...]
            func at(_ i: Int) -> CGPoint { CGPoint(x: n[i], y: n[i + 1]) }
            switch (kind, n.count) {
            case ("M", 2): path.move(to: at(0))
            case ("L", 2): path.addLine(to: at(0))
            case ("C", 6): path.addCurve(to: at(4), control1: at(0), control2: at(2))
            default: path.closeSubpath()
            }
        }
        return path
    }
}

extension Color {
    /// Färgen som sidan skriver den, till exempel #7FE0B4.
    init(hex: String) {
        let value = UInt32(hex.drop { $0 == "#" }, radix: 16) ?? 0xF4F4F4
        self.init(.sRGB, red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
`)
