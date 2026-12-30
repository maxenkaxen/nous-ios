// Allt som rör sig på samma sätt i hela appen: fjädrar som tar över fingrets fart, knappar som trycks ner och fåglar som flyger.
export const calm = matchMedia('(prefers-reduced-motion: reduce)')
const { abs, max, min, round, sign } = Math

/** Takten på skärmen, mätt i de första rörelserna. Servern skriver upp den, så att det går att se om telefonen ritar i 120. */
export const pace = { hz: 0, gaps: [] }
function time(gap) {
  if (pace.hz || gap > 40) return
  if (pace.gaps.push(gap) < 60) return
  const even = pace.gaps.sort((a, b) => a - b).slice(6, 54)
  pace.hz = round(1000 * even.length / even.reduce((a, b) => a + b))
}

/** Ett tal som fjädrar mot sitt mål. `draw` får det nya värdet varje bild. */
export class Spring {
  x = 0; v = 0; goal = 0; raf = 0
  constructor(draw, stiff = 340, damp = 33) { Object.assign(this, { draw, stiff, damp }) }
  stop() { cancelAnimationFrame(this.raf); this.raf = 0 }
  set(x) { this.stop(); this.x = this.goal = x; this.v = 0; this.draw(x) }
  /** Med `edge` är det klart så fort kanten är passerad, för det som ska ut ur bild. */
  to(goal, v = this.v, done, edge) {
    Object.assign(this, { goal, v, done, edge })
    if (calm.matches) { this.set(goal); return done?.() }
    if (!this.raf) { this.last = 0; this.raf = requestAnimationFrame(this.step) }
  }
  step = now => {
    let left = min(.034, this.last ? (now - this.last) / 1000 : .008)
    if (this.last) time(now - this.last)
    this.last = now
    for (; left > 0; left -= .004) { const h = min(.004, left); this.v += (this.stiff * (this.goal - this.x) - this.damp * this.v) * h; this.x += this.v * h }
    if (this.edge ? this.x >= this.edge : abs(this.v) < 12 && abs(this.goal - this.x) < .4) { const { done } = this; this.set(this.goal); return done?.() }
    this.draw(this.x)
    this.raf = requestAnimationFrame(this.step)
  }
}

/** Fingrets fart den sista tiondelen, i punkter per sekund. */
export class Trail {
  spots = []
  add(at, x) { this.spots.push([at, x]); while (this.spots.length > 2 && at - this.spots[0][0] > 90) this.spots.shift() }
  /** Har fingret vilat innan det släpper är farten noll. */
  speed(now) { const a = this.spots[0], b = this.spots.at(-1); return !a || b[0] === a[0] || now - b[0] > 70 ? 0 : 1000 * (b[1] - a[1]) / (b[0] - a[0]) }
}

/** Kod, tabeller och bottarnas rad rullar åt sidan själva, så länge det finns något kvar åt det hållet. */
export function scrollsAside(from, host, by) {
  for (let el = from; el && el !== host; el = el.parentElement) {
    const room = el.scrollWidth - el.clientWidth
    if (room > 1 && /auto|scroll/.test(getComputedStyle(el).overflowX) && (by > 0 ? el.scrollLeft > 1 : el.scrollLeft < room - 1)) return true
  }
  return false
}
/** Drar fingret åt sidan, neråt, eller går det inte att säga än? */
export function heading(dx, dy) { return max(abs(dx), abs(dy)) < 8 ? '' : abs(dx) > abs(dy) * 1.15 ? 'sida' : 'hojd' }
export const past = (x, edge) => edge + sign(x - edge) * abs(x - edge) * .18

/** Knappar trycks ner lika många punkter vad de än har för storlek, och studsar tillbaka. */
export function pressing() {
  let held
  const let_go = () => { held?.classList.remove('tryckt'); held = null }
  addEventListener('pointerdown', e => {
    let_go()
    const el = e.target.closest?.('button')
    if (!el || el.disabled || el.matches('.slapp, .duk > button')) return
    held = el; el.style.setProperty('--tryck', max(.86, 1 - 6 / (el.offsetWidth || 44))); el.classList.add('tryckt')
  }, { passive: true })
  for (const over of ['pointerup', 'pointercancel']) addEventListener(over, let_go, { passive: true })
}

// Fågeln man trycker på flyger upp till sin plats i chatten.
let flight = null
export function lift(el) { const bird = el.querySelector('.fagel'); flight = bird && !calm.matches ? { box: bird.getBoundingClientRect(), at: Date.now() } : null; return !!flight }
export function land(el) {
  const from = flight
  flight = null
  if (!el || !from || Date.now() - from.at > 500) return
  const to = el.getBoundingClientRect(), move = [{ transformOrigin: '0 0', transform: `translate(${from.box.left - to.left}px, ${from.box.top - to.top}px) scale(${from.box.width / to.width})` }, { transformOrigin: '0 0', transform: 'none' }]
  el.animate(move, { duration: 460, easing: 'cubic-bezier(.3, 1.25, .4, 1)' })
}
