// Bilderna på startsidan. Fjädern är en av dem (den ritas i vyer/chatt.js), och de andra ritas här i samma tunna streck.
// Håll dem luftiga: inga kluster, prickar i mängd, små hål eller streck som korsar varandra. Täta mönster är obehagliga att se på.
import { Component, html } from './preact.js'
import { tap } from './brygga.js'
import { calm } from './rorelse.js'

const { PI, sin, cos, abs, min, max, exp, floor } = Math
const ease = x => 1 - (1 - min(1, max(0, x))) ** 3, GREY = '#8A8A8A', WHITE = '#F4F4F4'
/** Varje tryck ger en vindpust som ebbar ut. */
const gusts = (t, touch) => touch.taps.reduce((g, k) => { const age = t - k.at; return g + exp(-age * 1.3) * sin(age * 5) * (k.x < 195 ? 1 : -1) }, 0)
/** Ett streck som ritas ut en bit i taget: åtta beziertal, och `s` säger hur långt det har kommit. */
const curve = (p, [x0, y0, x1, y1, x2, y2, x3, y3], s) => {
  if (s <= 0) return
  const l = (a, b) => a + (b - a) * s, ax = l(x0, x1), ay = l(y0, y1), bx = l(x1, x2), by = l(y1, y2), cx = l(x2, x3), cy = l(y2, y3), dx = l(ax, bx), dy = l(ay, by), ex = l(bx, cx), ey = l(by, cy)
  p.moveTo(x0, y0); p.bezierCurveTo(ax, ay, dx, dy, l(dx, ex), l(dy, ey))
}
const grey = p => { p.strokeStyle = GREY; p.lineWidth = 1; p.beginPath() }, white = (p, w = 2) => { p.strokeStyle = WHITE; p.lineWidth = w; p.beginPath() }
const long = (p, q, s) => { const n = (q.length - 2) / 6, far = s * n; for (let j = 0; j < n && far > j; j++) curve(p, q.slice(j * 6, j * 6 + 8), min(1, far - j)) }
const mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k)
/** Kurvan utan sin första bit, så att strecken inte trängs där de möts. */
const later = ([a, b, c, d, e, f, g, h], u) => { const l = (x, y) => x + (y - x) * u, one = (p, q, r, s) => { const x = l(p, q), y = l(q, r), z = l(r, s), v = l(x, y), w = l(y, z); return [l(v, w), w, z, s] }, x = one(a, c, e, g), y = one(b, d, f, h); return [x[0], y[0], x[1], y[1], x[2], y[2], x[3], y[3]] }

/** Varje bild är en funktion av tiden i sekunder, på en yta som är 390 x 480. */
const PICTURES = {
  seglet() {
    return (p, t, touch) => {
      const g = gusts(t, touch), roll = sin(t * .8) * .03 + g * .07, puff = 1 + .06 * sin(t * 1.1) + g * .15
      p.save(); p.translate(195, 250); p.scale(.92, .92); p.translate(-195, -254); p.save(); p.translate(196, 392); p.rotate(roll); p.translate(-196, -392); grey(p)
      for (let i = 0; i < 46; i++) { const k = i / 45, y = 90 + 256 * k, w = 128 * sin(PI * .5 * k ** .82) * puff, s = ease((t - .4 - (1 - k) * .4) / 1.1); curve(p, [206, y, 206 + w * .35, y + 16 * k + 2, 206 + w * .8, y + 18 * k, 206 + w, y + 4 + 6 * k], s) }
      for (let i = 0; i < 38; i++) { const k = i / 37, y = 122 + 224 * k, w = 104 * k ** .9 * puff, s = ease((t - .6 - (1 - k) * .4) / 1.1); curve(p, [190, y, 190 - w * .3, y + 14 * k, 190 - w * .74, y + 16 * k, 190 - w, y + 2], s) }
      p.stroke(); white(p, 2.6); curve(p, [198, 372, 198, 270, 198, 170, 198, 74], ease(t / .8)); p.stroke(); white(p, 2.6); curve(p, [76, 368, 120, 412, 270, 416, 326, 362], ease((t - .3) / .8)); p.stroke(); p.restore()
      grey(p); for (let i = 0; i < 5; i++) { const w = 150 - i * 20, y = 418 + i * 8, m = 200 + 7 * sin(t * .9 + i); curve(p, [m - w, y, m - w * .4, y + 4 * sin(t + i), m + w * .4, y - 4 * sin(t + i), m + w, y], ease((t - .8 - i * .06) / 1)) } p.stroke()
    }
  },
  fjarilen() {
    const up = [[4, -10, 10, -104, 62, -172, 142, -166], [4, 2, 56, -22, 112, -26, 160, -60]], low = [[4, 8, 48, 2, 96, 2, 126, 30], [4, 20, 14, 62, 26, 112, 46, 142]]
    return (p, t, touch) => {
      const g = gusts(t, touch), flap = .9 + .1 * sin(t * 1.4) - .3 * abs(g), Y = 268 + 5 * sin(t * .7); p.save(); p.translate(195, Y); p.rotate(.14); grey(p)
      for (const side of [-1, 1]) for (const [[a, b], n, wide, late] of [[up, 31, .13, .3], [low, 23, .12, .6]]) for (let i = 0; i < n; i++) {
        const k = i / (n - 1), e = 1 + wide * sin(PI * k), q = later(mix(a, b, k).map((v, j) => (j > 3 ? v * e : v) * (j % 2 ? 1 : side * flap)), i % 4 === 0 ? 0 : i % 2 === 0 ? .14 : .26)
        curve(p, q, ease((t - late - k * .4) / 1.2))
      }
      p.stroke(); white(p, 3); const s = ease(t / .7); p.moveTo(0, -24); p.lineTo(0, -24 + 78 * s); p.stroke(); white(p, 1.6); for (const side of [-1, 1]) curve(p, [0, -24, side * 5, -54, side * 14, -76, side * 30, -88], ease((t - .5) / .7)); p.stroke(); p.restore()
    }
  },
  ballongen() {
    const bez = (a, b, c, d, u) => (1 - u) ** 3 * a + 3 * (1 - u) ** 2 * u * b + 3 * (1 - u) * u * u * c + u ** 3 * d
    const side = Array.from({ length: 57 }, (_, i) => { const u = i / 28; return u <= 1 ? [bez(0, .56, 1, 1, u), bez(0, 0, .17, .40, u)] : [bez(1, 1, .40, .115, u - 1), bez(.40, .64, .84, 1, u - 1)] }).reverse()
    return (p, t, touch) => {
      const g = gusts(t, touch), X = 195 + 5 * sin(t * .5) + g * 14, top = 78 + 6 * sin(t * .7), H = 264, R = 126, tilt = sin(t * .5) * .02 + g * .05, spin = t * .14, s = ease((t - .1) / 1.8)
      p.save(); p.translate(X, top + H); p.rotate(tilt); p.translate(-X, -top - H)
      const rib = phi => { side.forEach(([w, v], j) => { if (1 - v > s) return; const x = X + R * w * sin(phi), y = top + H * v; j ? p.lineTo(x, y) : p.moveTo(x, y) }) }
      grey(p); const N = 56; let hot; for (let i = 0; i < N; i++) { const phi = ((i / N * 2 * PI + spin + PI) % (2 * PI)) - PI; if (abs(phi) > PI / 2) continue; if (i % 28 === 5) hot = phi; else rib(phi) } p.stroke()
      if (hot !== undefined) { white(p); rib(hot); p.stroke() }
      grey(p); for (const o of [-1, -.35, .35, 1]) curve(p, [X + o * 14, top + H, X + o * 13, top + H + 14, X + o * 12, top + H + 24, X + o * 11, top + H + 38], ease((t - .2) / .7)); p.stroke()
      white(p, 2.4); if (t > .1) { p.moveTo(X - 12, top + H + 38); p.lineTo(X + 12, top + H + 38); p.lineTo(X + 9, top + H + 58); p.lineTo(X - 9, top + H + 58); p.closePath() } p.stroke(); p.restore()
    }
  },
  kometen() {
    return (p, t, touch) => {
      const g = gusts(t, touch), N = 47, hx = 296, hy = 128, d = 2.3, along = (l, w) => [hx + cos(d) * l - sin(d) * w, hy + sin(d) * l + cos(d) * w]; grey(p)
      for (let i = 0; i < N; i++) {
        const k = i / (N - 1) * 2 - 1, a = d + k * 1.5, len = 372 * (1 - .5 * abs(k) ** 1.6) * (.9 + .1 * sin(i * 2.4 + t * .9)), wave = sin(t * .7 - 1) * 7 + g * 26
        curve(p, [hx + cos(a) * 33, hy + sin(a) * 33, ...along(66 + 10 * (1 - abs(k)), k * 50), ...along(len * .6, k * 58 + wave * .3), ...along(len, k * 84 + 16 + wave)], ease((t - .3 - abs(k) * .3) / 1.4))
      }
      p.stroke(); white(p, 2.4); p.arc(hx, hy, 23, -.8, -.8 + 2 * PI * ease(t / .9)); p.stroke(); p.restore()
    }
  },
  fyren() {
    return (p, t, touch) => {
      const g = gusts(t, touch), X = 118, lamp = 146, turn = .16 + .10 * sin(t * .45) + g * .12, side = y => 15 + 13 * (y - 172) / 228
      grey(p); for (let y = 180; y < 400; y += 6.2) { const band = floor((y - 180) / 44) % 2; if (band) continue; const w = side(y) * ease((t - .4 - (400 - y) / 500) / .8); p.moveTo(X - w, y); p.quadraticCurveTo(X, y + 4, X + w, y) }
      for (let i = 0; i < 25; i++) { const k = i / 24 * 2 - 1, a = turn + k * .27, l = 350 * (.9 + .1 * sin(i * 2.4 + t)), from = 26 + 30 * (i % 2), s = ease((t - 1 - abs(k) * .3) / 1.1); p.moveTo(X + cos(a) * from, lamp + sin(a) * from); p.lineTo(X + cos(a) * (from + (l - from) * s), lamp + sin(a) * (from + (l - from) * s)) }
      for (let i = 0; i < 5; i++) { const y = 412 + i * 7, w = 150 - i * 14, m = 190 + 8 * sin(t * .8 + i); curve(p, [m - w, y, m - w * .4, y + 4 * sin(t + i), m + w * .4, y - 4 * sin(t + i), m + w, y], ease((t - 1 - i * .06) / 1)) }
      p.stroke(); white(p, 2.4); const s = ease(t / .9); for (const d of [-1, 1]) { p.moveTo(X + d * 28, 402); p.lineTo(X + d * (28 - 13 * s), 402 - 230 * s) } p.moveTo(X - 21 * s, 172); p.lineTo(X + 21 * s, 172); p.stroke()
      if (t > .7) { white(p, 2.4); p.rect(X - 10, 130, 20, 41); p.moveTo(X - 15, 130); p.quadraticCurveTo(X - 8, 114, X, 108); p.quadraticCurveTo(X + 8, 114, X + 15, 130); p.closePath(); p.stroke() }
    }
  },
  draken() {
    return (p, t, touch) => {
      const g = gusts(t, touch), dx = 7 * sin(t * .7) + g * 16, dy = 5 * sin(t * 1.1), T = [262 + dx, 70 + dy], B = [170 + dx, 282 + dy], L = [146 + dx, 128 + dy], R = [310 + dx, 188 + dy], M = [229 + dx, 146 + dy], at = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]
      grey(p); for (const [a, b, n] of [[L, T, 15], [T, R, 15], [R, B, 23], [B, L, 23]]) for (let i = 1; i < n; i++) { const k = i / n, s = ease((t - .5 - k * .4) / .9), u = at(a, b, k), v = at(a === L || a === R ? a : M, a === L || a === R ? M : b, k), q = at(u, v, s); p.moveTo(...u); p.lineTo(...q) }
      for (let i = 0; i < 9; i++) { const k = (i - 4) * 3.1, w = q => 20 * sin(t * 1.4 - q); long(p, [B[0] + k * .35, B[1] + 4, B[0] - 30 + k + w(0) * .3, 318 + abs(k) * .2, B[0] + 60 + k + w(1), 330 + k, B[0] + 30 + k + w(1.6), 366 + k * .6, B[0] + 6 + k + w(2), 398 + k * .4, B[0] - 70 + k + w(2.6), 380 + k, B[0] - 112 + k + w(3), 436 + k * .3], ease((t - .9) / 1.6)) }
      p.stroke(); white(p, 2.4); const s = ease(t / .8); p.moveTo(...T); for (const q of [R, B, L, T]) p.lineTo(...q); p.globalAlpha = s; p.stroke(); p.globalAlpha = 1; white(p, 1.6); p.moveTo(...T); p.lineTo(...at(T, B, s)); p.moveTo(...L); p.lineTo(...at(L, R, s)); p.stroke()
    }
  },
  // Bara den ena vingen är streckad. Med streck på alla sidor gick det inte att se hur planet är vikt.
  planet() {
    const N = [340, 122], A = [44, 204], F = [142, 252], K = [170, 340], G = [196, 278], B = [262, 332], at = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]
    return (p, t, touch) => {
      const g = gusts(t, touch), s = ease(t / .9)
      p.save(); p.translate(200, 244 + 7 * sin(t * .8)); p.rotate(.045 * sin(t * .8 - 1) + g * .12); p.translate(-200, -236)
      grey(p); for (let i = 3; i < 18; i++) { const k = i / 18, from = at(N, A, k); p.moveTo(...from); p.lineTo(...at(from, at(N, F, k), ease(t - .5 - k * .5))) } p.stroke()
      white(p, 2.4); for (const line of [[N, A, F], [N, F], [F, K, G], [N, G], [G, B, N]]) line.forEach((q, i) => i ? p.lineTo(...at(line[i - 1], q, s)) : p.moveTo(...q)); p.stroke(); p.restore()
    }
  }
}

const ALL = ['fjadern', ...Object.keys(PICTURES)], mixed = () => { const all = [...ALL]; for (let i = all.length; i-- > 1;) { const j = floor(Math.random() * (i + 1)); [all[i], all[j]] = [all[j], all[i]] } return all }
/** Vilken bild som visas. `left` är de som är kvar innan alla har varit framme, `next` att det är dags för en ny, och `only` låser den i demot. */
export const art = { now: '', left: null, next: true, only: '' }
/** En ny bild för varje ny chatt, aldrig samma två gånger i rad. Allra första gången är det fjädern. */
export function picture(gone) {
  if (art.only) return art.only
  if (!art.next || gone && art.now) return art.now
  art.next = false
  if (!art.left) { art.left = mixed().filter(id => id !== 'fjadern'); return art.now = 'fjadern' }
  art.left = art.left.filter(id => ALL.includes(id))
  if (!art.left.length) { art.left = mixed(); if (art.left[0] === art.now) art.left.push(art.left.shift()) }
  return art.now = art.left.shift()
}

// Ytan är bredare än bilden, så att fyrens ljus når kanten på de största telefonerna.
const WIDE = 470, HIGH = 480, SIDE = (WIDE - 390) / 2, REST = 45
/** Ritar bilden. Efter en stund stannar den mjukt, så att den inte drar batteri när ingen rör den. */
export class Art extends Component {
  touch = { taps: [] }; t = 0; awake = 0
  componentDidMount() {
    const pen = this.el.getContext('2d'), draw = PICTURES[this.props.id]()
    const paint = () => { pen.setTransform(3, 0, 0, 3, SIDE * 3, 0); pen.clearRect(-SIDE, 0, WIDE, HIGH); pen.lineCap = pen.lineJoin = 'round'; draw(pen, this.t, this.touch) }
    if (calm.matches) { this.t = 9; return paint() }
    const step = now => {
      const gap = min(.05, (now - (this.last ?? now)) / 1000); this.last = now
      // Under tangentbordet och bakom en annan skärm syns bilden inte.
      if (!this.el.closest('.tangenter, .vy[inert]')) {
        this.awake += gap; const pace = min(1, max(0, (REST - this.awake) / 4)); this.t += gap * pace; paint()
        if (!pace) { this.raf = 0; return }
      }
      this.raf = requestAnimationFrame(step)
    }
    this.wake = () => { this.awake = 0; if (!this.raf) { this.last = undefined; this.raf = requestAnimationFrame(step) } }
    this.wake()
  }
  shouldComponentUpdate() { return false }
  componentWillUnmount() { cancelAnimationFrame(this.raf) }
  /** Ett tryck, räknat från bildens vänstra kant. */
  fire(x) { if (!this.wake) return; tap('latt'); this.touch.taps = [...this.touch.taps.slice(-3), { x: x - SIDE, at: this.t }]; this.wake() }
  render() { return html`<canvas ref=${el => { if (el) this.el = el }} width=${WIDE * 3} height=${HIGH * 3} style=${`display: block; width: ${WIDE}px; height: ${HIGH}px`}></canvas>` }
}
