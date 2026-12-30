// Gör om fåglarna i web/lib/figur.js till Shared/Birds.swift, så att Dynamic Island ritar samma figurer.
// Kör: node verktyg/faglar.mjs
import { writeFile } from 'node:fs/promises'
import { FIGURER, figur } from '../web/lib/figur.js'

const { hypot, max, min } = Math
// Ön får inte väga mycket. Därför görs konturen, hundratals små steg, om till så få kurvor som möjligt.
const TILLATET = .07

/** En sluten slinga med jämna steg. */
function jamn(s, steg) {
  const n = s.length, langd = [0]
  for (let i = 0; i < n; i++) langd.push(langd[i] + hypot(s[(i + 1) % n][0] - s[i][0], s[(i + 1) % n][1] - s[i][1]))
  const antal = max(12, Math.round(langd[n] / steg)), ut = []
  for (let i = 0, j = 0; i < antal; i++) { const l = langd[n] * i / antal; while (langd[j + 1] < l) j++; const k = (l - langd[j]) / (langd[j + 1] - langd[j] || 1), a = s[j], b = s[(j + 1) % n]; ut.push([a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]) }
  return ut
}
/** Kurvan som ligger närmast punkterna, med givna riktningar i ändarna, och hur långt ifrån den hamnar. */
function kurva(p, r0, r1) {
  const n = p.length - 1, a = p[0], d = p[n], u = [0]
  for (let i = 1; i <= n; i++) u.push(u[i - 1] + hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]))
  let t = u.map(x => x / u[n]), b, c, fel
  for (let varv = 0; varv < 6; varv++) {
    let c00 = 0, c01 = 0, c11 = 0, x0 = 0, x1 = 0
    for (let i = 0; i <= n; i++) {
      const s = t[i], q = 1 - s, b0 = q * q * q + 3 * q * q * s, b3 = s * s * s + 3 * q * s * s, A = [r0[0] * 3 * q * q * s, r0[1] * 3 * q * q * s], B = [-r1[0] * 3 * q * s * s, -r1[1] * 3 * q * s * s], w = [p[i][0] - a[0] * b0 - d[0] * b3, p[i][1] - a[1] * b0 - d[1] * b3]
      c00 += A[0] * A[0] + A[1] * A[1]; c01 += A[0] * B[0] + A[1] * B[1]; c11 += B[0] * B[0] + B[1] * B[1]; x0 += A[0] * w[0] + A[1] * w[1]; x1 += B[0] * w[0] + B[1] * w[1]
    }
    const det = c00 * c11 - c01 * c01, tredje = u[n] / 3; let l0 = (x0 * c11 - x1 * c01) / det, l1 = (c00 * x1 - c01 * x0) / det
    if (!(l0 > u[n] * .02 && l1 > u[n] * .02)) l0 = l1 = tredje
    b = [a[0] + r0[0] * l0, a[1] + r0[1] * l0]; c = [d[0] - r1[0] * l1, d[1] - r1[1] * l1]; fel = 0
    t = t.map((s, i) => {
      const q = 1 - s, B = k => q * q * q * a[k] + 3 * q * q * s * b[k] + 3 * q * s * s * c[k] + s * s * s * d[k], D = k => 3 * q * q * (b[k] - a[k]) + 6 * q * s * (c[k] - b[k]) + 3 * s * s * (d[k] - c[k]), ex = B(0) - p[i][0], ey = B(1) - p[i][1], dx = D(0), dy = D(1)
      fel = max(fel, hypot(ex, ey)); return max(0, min(1, s - (ex * dx + ey * dy) / (dx * dx + dy * dy || 1)))
    })
  }
  return { b, c, d, fel }
}
const T = x => Number(x.toFixed(2))
/** Så få kurvor som går, hela varvet runt. `punkt` flyttar till rutan i Swift. */
function bana(slinga, punkt) {
  const s = jamn(slinga, .3).map(punkt), n = s.length, at = i => s[(i + n) % n], rikt = i => { const x = at(i + 2)[0] - at(i - 2)[0], y = at(i + 2)[1] - at(i - 2)[1], l = hypot(x, y); return [x / l, y / l] }
  let ut = 'M' + s[0].map(T).join(' ')
  for (let i = 0; i < n;) {
    let bast = null, kort = min(3, n - i)
    for (let m = kort; m <= min(n - i, 90); m++) { const k = kurva(Array.from({ length: m + 1 }, (_, j) => at(i + j)), rikt(i), rikt(i + m)); if (k.fel < TILLATET || !bast) bast = { ...k, m }; else if (m > bast.m + 10) break }
    ut += 'C' + [...bast.b, ...bast.c, ...bast.d].map(T).join(' '); i += bast.m
  }
  return ut + 'Z'
}
/** Punkterna i en bana av M, L och Q, med y uppåt som i konturen. */
const punkter = d => d.split('Z').filter(Boolean).map(del => { const ut = []; for (const [, c, n] of del.matchAll(/([MLQ])([^MLQ]*)/g)) { const p = n.trim().split(/[ ,]+/).map(Number); if (c !== 'Q') { ut.push(p); continue } const [x, y] = ut.at(-1); for (let i = 1; i <= 4; i++) { const t = i / 4, q = 1 - t; ut.push([0, 1].map(k => q * q * [x, y][k] + 2 * q * t * p[k] + t * t * p[k + 2])) } } return ut })

const rader = FIGURER.map(namn => {
  const f = figur(namn, { vrid: 28, luta: 5 }), kropp = punkter(f.kropp), nabb = punkter(f.nabb), svart = [...f.marken, ...f.ogon].flatMap(punkter), alla = [...kropp, ...nabb].flat()
  // Varje fågel fyller rutan, 48 gånger 48, med plats att nicka.
  const [x0, y0, x1, y1] = [min(...alla.map(p => p[0])), min(...alla.map(p => p[1])), max(...alla.map(p => p[0])), max(...alla.map(p => p[1]))], k = 43 / max(x1 - x0, y1 - y0), punkt = ([x, y]) => [24 + (x - (x0 + x1) / 2) * k, 24 + (y - (y0 + y1) / 2) * k]
  return [namn, ...[kropp, svart, nabb].map(del => del.map(s => bana(s, punkt)).join(''))]
})
await writeFile(new URL('../Shared/Birds.swift', import.meta.url), `import SwiftUI

// Skapad av verktyg/faglar.mjs ur web/lib/figur.js. Ändra där i stället.

/// En stilla fågel, för Dynamic Island och låsskärmen där webbsidan inte får rita.
struct Bird: Shape {
    /// Delarna ligger på varandra: kroppen i botens färg, ögonen och ränderna i svart och näbben i sin egen färg.
    enum Part { case body, marks, beak }
    let name: String
    var part = Part.body

    static let all: [String: (body: String, marks: String, beak: String)] = [
${rader.map(([namn, ...delar]) => `        "${namn}": (${delar.map(d => `"${d}"`).join(',\n            ')})`).join(',\n')}
    ]

    /// Samma regel som nabb() i web/lib/fagel.js.
    static func beak(_ name: String, _ color: String) -> String {
        if name == "korp" || all[name] == nil, color == "#F4F4F4" { return "#8E8E96" }
        return color == "#FFC65C" || name == "stork" ? "#FF7A66" : "#FFC65C"
    }

    func path(in rect: CGRect) -> Path {
        let bird = Self.all[name] ?? Self.all["korp"]!, side = min(rect.width, rect.height), scale = side / 48
        return Self.read(part == .body ? bird.body : part == .marks ? bird.marks : bird.beak).applying(CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2).scaledBy(x: scale, y: scale))
    }

    /// M, C och Z med fasta mått.
    static func read(_ text: String) -> Path {
        var path = Path()
        var rest = text[...]
        while let kind = rest.popFirst() {
            let end = rest.firstIndex(where: \\.isLetter) ?? rest.endIndex, n = rest[..<end].split(separator: " ").compactMap { Double($0) }
            rest = rest[end...]
            func at(_ i: Int) -> CGPoint { CGPoint(x: n[i], y: n[i + 1]) }
            switch (kind, n.count) {
            case ("M", 2): path.move(to: at(0))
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
for (const [namn, ...delar] of rader) console.log(namn, delar.map(d => d.split('C').length - 1).join(' + '), 'kurvor')
