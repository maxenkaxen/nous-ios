// Fåglarna på sidorna: new Fagel(host, { shape, tint, mood, size }), set(props) och destroy(). Formerna räknas ut i figur.js.
import { figur } from './figur.js'

const { sin, cos, abs, max, min, PI, exp } = Math
const puls = (t, varv, langd) => { const x = (t % varv) / langd; return x < 1 ? sin(x * PI) : 0 }, mjuk = x => x * x * (3 - 2 * x)
const blink = t => min(1, 1.6 * (puls(t, 3.9, .17) + puls(t + 1.1, 9.7, .17)))

// vrid och luta i grader, rull är lutningen på linan, sy hopklämningen och hopp höjden i ritningens mått.
const VILA = { vrid: 36, luta: 4, rull: 0, sy: 1, hopp: 0, blund: 0, stor: 1, glad: 0, ly: 0 }
const LAGEN = {
  vila: t => ({ vrid: 38 - 26 * mjuk(puls(t + 1, 7.3, 2.4)), luta: 3 + 3 * sin(t * .8), sy: 1 + .012 * sin(t * 2), blund: blink(t) }),
  startar: t => ({ vrid: 36 - 360 * (1 - mjuk(min(1, t / .9))) }),
  lyssnar: t => ({ vrid: 24, luta: 8, rull: -7 + 2 * sin(t * 2.4), stor: 1.12 + .05 * sin(t * 5), blund: blink(t), sy: 1 + .02 * sin(t * 5) }),
  skriver: t => ({ vrid: 34, luta: -12 + 5 * sin(t * 8), sy: 1 + .025 * sin(t * 8), blund: blink(t) }),
  jobbar: t => { const x = t % 3.6, gung = x < 2.5; return { vrid: 38 + 360 * mjuk(min(1, max(0, (x - 2.5) / 1.1))), luta: -8, rull: gung ? 6 * sin(t * 7) : 0, sy: 1 + .035 * abs(sin(t * 7)), hopp: gung ? 1.6 * abs(sin(t * 7)) : 0, blund: .12 } },
  letar: t => ({ vrid: 44 * sin(t * 1.9), luta: 4 + 6 * sin(t * 3.1), rull: 3 * sin(t * 1.9), blund: blink(t) }),
  fragar: t => ({ vrid: 20, luta: 6, rull: 10 + 1.5 * sin(t * 2), stor: 1.14, blund: blink(t), sy: 1 + .012 * sin(t * 2) }),
  klar: t => { const s = sin(t * 6.4), h = max(0, s); return { vrid: 30, luta: 8, glad: 1, hopp: 9 * h, sy: 1 + .1 * h - .1 * max(0, -s), rull: 5 * sin(t * 3.2) } },
  sover: t => ({ vrid: 34, luta: -9, blund: 1, sy: .93 + .025 * sin(t * 1.3), rull: 4 })
}
LAGEN.notis = LAGEN.vila

/** Näbben är gul, utom på gula fåglar och storken. Hugin är svartvit rakt igenom. Samma regel finns i Shared/Birds.swift. */
export const nabb = (fagel, farg) => fagel === 'korp' && farg === '#F4F4F4' ? '#8E8E96' : farg === '#FFC65C' || fagel === 'stork' ? '#FF7A66' : '#FFC65C'

// Den blå pricken sitter vid fågelns övre kant, utan att täcka ögat.
const PRICK = { korp: [15.5, -33], duva: [14, -33.5], gok: [13, -37], hackspett: [11, -31.5], uggla: [18, -35], skata: [14, -29.5], larka: [15, -29], stork: [10.5, -41] }

// Ungefär hur många punkter fågeln flyttar sig när ett mått ändras ett steg, på en 48 punkter stor fågel.
const SYNS = { vrid: .31, luta: .31, rull: .8, sy: 45, hopp: 1, blund: 8, stor: 5, glad: 99, ly: .6 }

const varv = grader => ((grader + 180) % 360 + 360) % 360 - 180
const MALL = '<g><path/><path/><path fill="#000"/><path/><path fill="#000"/></g><circle r="4.6" fill="#3E7BFF" stroke="#000" stroke-width="2.4" style="display: none"/>'

function rita(svg, fagel, farg, o) {
  const f = figur(fagel, o), { rull, sy } = o, bricka = svg.lastElementChild, [bak, kropp, marken, fram, ogon] = svg.firstElementChild.children
  // Den lägsta punkten nuddar alltid linan, hur fågeln än lutar.
  const v = rull * PI / 180, si = sin(v) / sy, co = cos(v) * sy; let ned = -99
  for (const s of f.kant) for (const [x, y] of s) ned = max(ned, x * si - y * co)
  svg.firstElementChild.setAttribute('transform', `translate(0 ${(-o.hopp - ned).toFixed(2)}) rotate(${rull.toFixed(2)}) scale(${(1 / sy).toFixed(3)} ${sy.toFixed(3)})`)
  const satt = (el, d, fill) => { el.setAttribute('d', d || 'M0 0'); if (fill) el.setAttribute('fill', fill) }, gul = nabb(fagel, farg)
  satt(bak, f.fram ? '' : f.nabb, gul); satt(kropp, f.kropp, farg); satt(marken, f.marken.join('')); satt(ogon, f.ogon.join('')); satt(fram, f.fram ? f.nabb : '', gul)
  bricka.style.display = o.notis ? '' : 'none'
  if (o.notis) { const [x, y] = PRICK[fagel] ?? PRICK.korp; bricka.setAttribute('cx', x); bricka.setAttribute('cy', y) }
}

export class Fagel {
  constructor(host, props) {
    this.props = { shape: 'korp', tint: '#F4F4F4', mood: 'vila', size: 72, ...props }
    const el = this.el = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
    el.setAttribute('viewBox', '-24 -48 48 48'); el.setAttribute('aria-hidden', 'true'); el.style.cssText = 'display: block; flex: none; overflow: visible'; el.innerHTML = MALL
    host.replaceChildren(el)
    this.nu = { ...VILA }; this.t = Math.random() * 6; this.blickT = -9; this.matt()
    this.lugn = matchMedia('(prefers-reduced-motion: reduce)')
    // Blicken följer fingret en stund.
    this.peka = e => { const r = el.getBoundingClientRect(), kant = x => max(-1, min(1, x)); if (!r.width) return; this.blick = [kant((e.clientX - r.x - r.width / 2) / 110), kant((r.y + r.height / 2 - e.clientY) / 110)]; this.blickT = this.t }
    addEventListener('pointerdown', this.peka, { passive: true }); addEventListener('pointermove', this.peka, { passive: true })
    this.syns = new IntersectionObserver(r => { this.borta = !r.at(-1).isIntersecting; this.vakna() }); this.syns.observe(el)
    // Skärmens egen takt när något rör sig. En fågel som knappt rör sig ser efter ibland, och en som inte syns gör ingenting.
    this.varje = nu => {
      this.raf = 0
      const rors = this.tick(nu)
      if (this.borta || this.lugn.matches) return
      if (rors) this.raf = requestAnimationFrame(this.varje)
      else this.vilar = setTimeout(() => { this.vilar = 0; this.raf = requestAnimationFrame(this.varje) }, 30)
    }
    this.andrad = () => this.vakna(); this.lugn.addEventListener('change', this.andrad)
    this.tick(performance.now()); this.vakna()
  }
  set(props) {
    const forr = this.props.mood
    Object.assign(this.props, props); this.ritad = false
    if (forr !== this.props.mood) { this.t = 0; this.blickT = -9; this.nu.vrid = varv(this.nu.vrid) }
    this.matt(); this.vakna()
  }
  vakna() { clearTimeout(this.vilar); this.vilar = 0; this.raf ||= requestAnimationFrame(this.varje) }
  matt() { this.el.setAttribute('width', this.props.size); this.el.setAttribute('height', this.props.size) }
  destroy() { cancelAnimationFrame(this.raf); clearTimeout(this.vilar); this.syns.disconnect(); removeEventListener('pointerdown', this.peka); removeEventListener('pointermove', this.peka); this.lugn.removeEventListener('change', this.andrad) }
  tick(tid) {
    const { shape, tint, mood, size } = this.props, still = this.lugn.matches, gatt = tid - (this.forra ?? tid)
    this.forra = tid
    // Det som inte syns eller inte rör sig ritas en gång.
    if (this.ritad && (this.borta || still)) return false
    const dt = min(.1, gatt / 1000), nu = this.nu, mal = { ...VILA }
    if (!still) this.t += dt
    Object.assign(mal, (LAGEN[mood] ?? LAGEN.vila)(still ? .6 : this.t))
    if (this.blick && this.t - this.blickT < 2.5 && (mood === 'vila' || mood === 'notis')) { mal.vrid = 34 * this.blick[0]; mal.luta = 2 - 7 * this.blick[1]; mal.ly = 5 * this.blick[1] }
    const k = still ? 1 : 1 - exp(-dt * 16)
    for (const x in VILA) { const d = x === 'vrid' ? varv(mal[x] - nu[x]) : mal[x] - nu[x]; nu[x] += x === 'glad' ? d : d * (x === 'blund' || x === 'hopp' ? min(1, k * 2.4) : k) }
    // En ändring som är mindre än en prick på skärmen behöver inte ritas.
    let flytt = 0
    if (this.ritad) for (const x in VILA) flytt += abs(nu[x] - this.ritad[x]) * SYNS[x]
    if (this.ritad && flytt * size / 48 < .12) return false
    this.ritad = { ...nu }
    rita(this.el, shape, tint, { ...nu, liten: size < 60, notis: mood === 'notis' })
    return true
  }
}
