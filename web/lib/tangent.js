// Tangentbordet. Fältet följer det på pricken, i samma kurva och takt som iOS själv.
// Sidan räknas aldrig om mitt i rörelsen. Allt ligger kvar i den höga skärmen och flyttas, och platsen byts först när det står stilla.
import { on } from './brygga.js'
import { calm } from './rorelse.js'
const { abs, max, min, ceil } = Math
const root = document.documentElement

/** Det som rullar får rätta till sig när skärmen byter höjd. Det får veta hur långt det var kvar till slutet. */
export const settle = new WeakMap()
let laid = 0, goal = 0, moving = null

// Om appen inte säger hur tangentbordet rör sig.
function bezier(x1, y1, x2, y2) {
  const at = (a, b, t) => 3 * a * t * (1 - t) ** 2 + 3 * b * t * t * (1 - t) + t ** 3
  return x => { let low = 0, high = 1; for (let i = 0; i < 24; i++) { const t = (low + high) / 2; if (at(x1, x2, t) < x) low = t; else high = t } return at(y1, y2, low) }
}
const usual = bezier(.38, .7, .125, 1)
const read = steps => steps?.length > 1 ? x => { const i = min(x, 1) * (steps.length - 1), n = min(steps.length - 2, i | 0); return steps[n] + (steps[n + 1] - steps[n]) * (i - n) } : usual

const top = el => el.getBoundingClientRect().top
/** Allt som flyttar sig, och det i varje del som visar var den är. */
function parts() {
  const all = []
  for (const el of document.querySelectorAll('.skarm :is(.bas, .ner)')) all.push({ el, mark: el })
  for (const el of document.querySelectorAll('.skarm .start')) all.push({ el, mark: el.querySelector('h1') })
  for (const el of document.querySelectorAll('.skarm main')) if (el.firstElementChild) all.push({ el, mark: el.firstElementChild, pane: true })
  // Sökfältet i menyn, när menyn är framme.
  for (const el of document.querySelectorAll('nav .menybas')) if (el.closest('nav').style.visibility !== 'hidden') all.push({ el, mark: el })
  return all
}

/** Fältet man skriver i ska synas ovanför tangentbordet. */
function reveal(pane, soft) {
  const el = document.activeElement
  if (!laid || el === document.body || !pane.contains(el)) return
  const over = el.getBoundingClientRect().bottom + 14 - pane.getBoundingClientRect().bottom
  if (over > 0) pane.scrollBy({ top: over, behavior: soft ? 'smooth' : 'instant' })
}
function lay(h) {
  const all = [...document.querySelectorAll('.skarm main')].map(el => [el, el.scrollHeight - el.clientHeight - el.scrollTop])
  laid = h
  root.style.setProperty('--tb', h + 'px'); root.classList.toggle('uppe', h > 0)
  for (const [el, left] of all) { const own = settle.get(el); if (own) own(left); else reveal(el) }
}

function halt() {
  if (!moving) return
  clearTimeout(moving.timer)
  for (const run of moving.runs) run.cancel()
  moving = null
}
/** Var varje del är just nu, räknat från sin plats i sidan. */
function away() {
  if (!moving) return new Map()
  const { runs, length, step, all } = moving, p = step(min(length, runs[0].currentTime ?? 0))
  return new Map(all.map(x => [x.el, x.a + (x.b - x.a) * p]))
}

export function move({ h = 0, ms = 0, kurva, sedan }) {
  if (h === goal) return
  goal = h; root.classList.toggle('tangenter', h > 0)
  const still = calm.matches || !ms, was = away(), before = laid
  halt()
  if (still) return lay(h)
  const all = parts(), seen = all.map(x => top(x.mark) + (was.get(x.el) ?? 0)), held = all.map(x => x.pane && x.el.scrollTop)
  lay(h)
  const end = all.map(x => top(x.mark)), later = h > before
  // På väg upp ligger den höga skärmen kvar tills tangentbordet är uppe.
  if (later) { lay(before); all.forEach((x, i) => { if (x.pane) x.el.scrollTop = held[i] }) }
  all.forEach((x, i) => { const start = later ? top(x.mark) : end[i]; x.a = seen[i] - start; x.b = end[i] - start })
  const go = all.filter(x => abs(x.a) > .5 || abs(x.b) > .5)
  if (!go.length) { if (later) lay(h); return }
  // Beskedet kommer några millisekunder efter att tangentbordet har börjat. Fältet hinner ikapp mjukt i stället för att hoppa,
  // och är beskedet riktigt sent får det hellre komma fram strax efter.
  const curve = read(kurva), late = max(0, min(50, sedan ? Date.now() - sedan : 0)), length = max(90, ms - late), missed = curve(late / ms)
  const step = t => curve((late + t) / ms) - missed * max(0, 1 - t / 120) ** 2
  const n = ceil(length / 8), steps = Array.from({ length: n + 1 }, (_, i) => i === n ? 1 : step(length * i / n))
  const over = () => { if (moving !== now) return; halt(); if (later) lay(h) }
  const now = moving = { all: go, length, step, timer: setTimeout(over, length + 150) }
  now.runs = go.map(x => x.el.animate(steps.map(p => ({ translate: `0 ${(x.a + (x.b - x.a) * p).toFixed(2)}px` })), { duration: length, fill: 'both' }))
  now.runs[0].onfinish = over
}

on('tangentbord', move)
// Går man till ett annat fält medan tangentbordet är uppe ska det också synas.
addEventListener('focusin', e => { const pane = e.target.closest?.('main'); if (pane && laid && !moving) requestAnimationFrame(() => reveal(pane, true)) })
