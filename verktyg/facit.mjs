// Skriver Tests/motor-facit.json: vad design/motor.js ritar i ett antal lägen. NousTests jämför Swift med det.
//   node verktyg/facit.mjs
import { readFileSync, writeFileSync } from 'node:fs'
const at = path => new URL('../' + path, import.meta.url)
await import(at('design/motor.js'))
const { NousArt } = globalThis
// Samma längdmått som i Swift. hypot avrundas olika, och då kan två lika långa linjer byta plats.
Math.hypot = (x, y) => Math.sqrt(x * x + y * y)
NousArt.load(JSON.parse(readFileSync(at('design/nous-art.json'), 'utf8')))
const r = x => Math.round(x * 1e4) / 1e4

function record(scene) {
  const out = []
  let path = [], arc = null
  const ctx = {
    globalAlpha: 1, save() {}, restore() {}, setLineDash() {}, closePath() {},
    createRadialGradient: (x, y, _a, _b, _c, radius) => ({ x, y, radius, stops: [], addColorStop(at, color) { this.stops.push(+color.match(/([\d.e-]+)\)$/)[1]) } }),
    fillRect() { const g = ctx.fillStyle; out.push(['glow', r(g.stops[0] / 0.36), r(g.x), r(g.y), r(g.radius)]) },
    beginPath() { path = []; arc = null }, moveTo(x, y) { path.push([x, y]) }, lineTo(x, y) { path.push([x, y]) },
    arc(x, y, radius) { arc = [x, y, radius] },
    // Var sjunde punkt räcker och håller filen liten.
    fill() { out.push(arc ? ['dot', r(ctx.globalAlpha), ...arc.map(r)] : ['fill', r(ctx.globalAlpha), path.length, ...path.filter((_, i) => i % 7 === 0).flat().map(r)]) },
    stroke() { if (arc) out.at(-1)[0] = 'pearl' }
  }
  NousArt.draw(ctx, scene, { line: 'linje', back: 'bak', glow: '1,2,3', px: scene.px })
  return out
}

const box = { cx: 195, cy: 300, w: 340 }, small = { cx: 195, cy: 690, w: 132 }
const scenes = []
// Passaren finns kvar i förlagan, men appen använder den inte.
for (const name of NousArt.names.filter(name => name !== 'comp')) for (const t of [1, 3.37, 12.9]) scenes.push({ name, box, t, px: 1.45 })
scenes.push({ name: 'hands', box, t: 2, touch: 1, px: 1.45 }, { name: 'shell', box, t: 0.4, open: 0.3, show: 0.35, px: 1.45 }, { name: 'shell', box, t: 0.9, open: 0.8, show: 0.8, px: 1.45 },
  { name: 'hands', box: small, t: 1, px: 1.1, alpha: 0.6 })
for (const [prev, name] of [['shell', 'hands'], ['hands', 'think'], ['think', 'lant'], ['lant', 'hands'], ['hands', 'icar'], ['icar', 'shell']])
  for (const m of [0.1, 0.5, 0.9]) scenes.push({ prev, prevBox: small, prevTouch: 1, name, box, m, t: 2.2, open: 0.6, px: 1.45 })
writeFileSync(at('Tests/motor-facit.json'), '[\n' + scenes.map(s => JSON.stringify({ ...s, shapes: record(s) })).join(',\n') + '\n]\n')
console.log(scenes.length, 'lägen')
