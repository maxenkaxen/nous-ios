// Nyårskvällen och nyårsdagen är fjädern på startsidan utbytt mot ett fyrverkeri i samma tunna streck.
import { Component, html } from './preact.js'
import { tap } from './brygga.js'

/** Från klockan 17 den 31 december till och med den 1 januari, efter telefonens klocka. Demot visar det när som helst. */
export const party = { on: false }
export const newYear = (now = new Date()) => party.on || (now.getMonth() === 11 ? now.getDate() === 31 && now.getHours() > 16 : now.getMonth() === 0 && now.getDate() === 1)

/** En raket som har slagit ut: strålar åt alla håll på ett klot, som böjer av neråt, och en gnista ytterst på varje. */
export function burst(rays, r) {
  const n = v => v.toFixed(1); let d = '', sparks = ''
  for (let i = 0; i < rays; i++) {
    const up = 1 - (2 * i + 1) / rays, out = Math.sqrt(1 - up * up) * r * (.88 + .12 * Math.sin(i * 7.3)), a = i * 2.39996, x = Math.cos(a) * out, y = Math.sin(a) * out, fall = r * .17
    d += `M${n(x * .16)} ${n(y * .16)}Q${n(x * .72)} ${n(y * .72 - fall * .1)} ${n(x)} ${n(y + fall)}`
    sparks += `M${n(x)} ${n(y + fall)}h.01`
  }
  return { d, sparks }
}
const BIG = burst(120, 158), SMALL = burst(54, 74)
const Bloom = ({ at: [x, y], shape, c, wait = 0 }) => html`<g transform=${`translate(${x} ${y})`} style=${`--vanta: ${wait}s`}><path class="stralar" d=${shape.d} stroke=${c} stroke-width="1" /><path class="gnistor" d=${shape.sparks} stroke="#F4F4F4" stroke-width="2.4" /></g>`

/** Tre raketer när sidan öppnas. Varje tryck på himlen skickar upp en till, i någon av bottarnas färger. */
export class Sky extends Component {
  state = { more: [] }; count = 0
  fire(x, y, colors) {
    tap('latt'); const id = ++this.count
    this.setState(({ more }) => ({ more: [...more.slice(-5), { id, x, y, c: colors[id % colors.length] }] }))
    setTimeout(() => this.setState(({ more }) => ({ more: more.filter(m => m.id !== id) })), 2400)
  }
  render({ colors }, { more }) {
    return html`<svg width="390" height="500" viewBox="0 0 390 500" style="display: block; overflow: visible" fill="none" stroke-linecap="round">
<path class="raket" pathLength="1" d="M128 418Q184 338 205 236" stroke="#F4F4F4" stroke-width="2" />
<${Bloom} at=${[205, 236]} shape=${BIG} c="#8A8A8A" wait=${.5} /><${Bloom} at=${[84, 112]} shape=${SMALL} c=${colors[0]} wait=${1} /><${Bloom} at=${[318, 92]} shape=${SMALL} c=${colors[1] ?? colors[0]} wait=${1.35} />
${more.map(m => html`<g key=${m.id} class="small">${html`<${Bloom} at=${[m.x, m.y]} shape=${SMALL} c=${m.c} />`}</g>`)}</svg>`
  }
}
