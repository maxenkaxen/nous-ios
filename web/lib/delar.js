import { Component, html } from './preact.js'
import { tap } from './brygga.js'
import { Fagel as Bird } from './fagel.js'
import { IKONER } from './former.js'
import { calm, land } from './rorelse.js'

/** Fågeln i designen, inuti sidan. Den byter form och läge av sig själv när något ändras. */
export class Fagel extends Component {
  componentDidMount() { this.bird = new Bird(this.host, this.look(this.props)); if (this.props.lands) land(this.host) }
  look({ shape, tint, mood, size }) { return { shape, tint, mood: mood ?? 'vila', size } }
  shouldComponentUpdate(next) {
    const now = this.look(next), before = this.look(this.props)
    if (Object.keys(now).some(k => now[k] !== before[k])) this.bird?.set(now)
    return next.size !== this.props.size
  }
  componentWillUnmount() { this.bird?.destroy(); this.bird = null }
  render({ size }) { return html`<span class="fagel" aria-hidden="true" ref=${el => { if (el) this.host = el }} style=${`display: block; flex: none; width: ${size}px; height: ${size}px`}></span>` }
}

const Line = ({ k, t, on }) => html`<svg class=${'ikon' + (on ? '' : ' still')} aria-hidden="true" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" style="flex: none">${(IKONER[k] ?? IKONER.penna).map(([d, c]) => html`<path class=${c} d=${d} />`)}</svg><span style="min-width: 0; overflow-wrap: anywhere">${t}</span>`
/** Ett steg med sin lilla ikon. Bara det som pågår rör sig. */
export const Step = ({ k, t, on }) => html`<li style=${`display: flex; align-items: center; gap: 10px; font-size: 15px; line-height: 1.35; color: ${on ? '#F4F4F4' : '#A6A6A6'}`}><${Line} k=${k} t=${t} on=${on} /></li>`
/** `steps` är [ikon, text]. Med `run` pågår det sista. `ids` låter en rad vara samma rad när de äldsta faller bort. */
export const Steps = ({ steps, run, ids }) => html`<ul class=${run ? 'nya' : ''} style="list-style: none; display: flex; flex-direction: column; gap: 8px; margin: 0; padding: 0">${steps.map(([k, t], i) => html`<${Step} key=${ids?.[i] ?? i} k=${k} t=${t} on=${!!run && i === steps.length - 1} />`)}</ul>`
/** Det en bot har gjort, samlat i några få rader: [ikon, text, det som ingår]. Ett tryck visar det som ingår. */
export class Heaps extends Component {
  state = { open: -1 }
  render({ steps }, { open }) {
    return html`<ul style="list-style: none; display: flex; flex-direction: column; gap: 8px; margin: 0; padding: 0">${steps.map(([k, t, more], i) => more?.length > 0 ? html`<li key=${i}><button type="button" class="hog" aria-expanded=${open === i} onClick=${() => { tap('val'); this.setState({ open: open === i ? -1 : i }) }}><${Line} k=${k} t=${t} /><svg class=${'vinkel' + (open === i ? ' ner-at' : '')} aria-hidden="true" width="7" height="12" viewBox="0 0 10 18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button><div class=${'veck' + (open === i ? ' uppe' : '')} aria-hidden=${open !== i}><div><div style="padding: 10px 0 4px 30px"><${Steps} steps=${more} /></div></div></div></li>` : html`<${Step} key=${i} k=${k} t=${t} />`)}</ul>`
  }
}

const icon = (size, box, width, paths) => ({ s = size } = {}) => html`<svg aria-hidden="true" width=${s} height=${s} viewBox=${`0 0 ${box} ${box}`} fill="none" stroke="currentColor" stroke-width=${width} stroke-linecap="round" stroke-linejoin="round">${paths}</svg>`
export const Back = icon(22, 22, 1.9, html`<path d="M13.500 4 6.5 11l7 7" />`)
export const Up = icon(20, 20, 2.2, html`<path d="M10 16.5v-13M4.500 9 10 3.5 15.5 9" />`)
export const Voice = icon(22, 22, 2, html`<path d="M3 9v4M7 6v10M11 3v16M15 6v10M19 9v4" />`)
export const Screen = icon(22, 22, 1.7, html`<path d="M2.500 4h17v11.500h-17ZM7.500 19h7M11 15.5V19" />`)
export const Edit = ({ s = 20 }) => html`<svg aria-hidden="true" width=${s} height=${s} viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M10 4H6a2.500 2.5 0 0 0-2.500 2.5V16A2.500 2.5 0 0 0 6 18.5h9.500A2.500 2.5 0 0 0 18 16v-4" /><path d="m9 13 .5-2.8L16.700 3a1.600 1.6 0 0 1 2.3 2.3l-7.200 7.2L9 13Z" /></svg>`

/** Byter ett ord mot ett annat: det gamla lyfter och tonar bort medan det nya kommer underifrån. */
export class Swap extends Component {
  nr = 0; old = null
  render({ text, kind = '', cut }) {
    if (this.text !== undefined && this.text !== text) { this.old = { text: this.text, nr: this.nr++, kind: this.kind }; clearTimeout(this.timer); this.timer = setTimeout(() => { this.old = null; this.setState({}) }, 300) }
    this.text = text; this.kind = kind
    return html`<span class=${'byte' + (cut ? ' kapad' : '')}>${this.old && html`<span key=${this.old.nr} class=${'bytut ' + this.old.kind} aria-hidden="true">${this.old.text}</span>`}<span key=${this.nr} class=${(this.nr ? 'bytin ' : '') + kind}>${text}</span></span>`
  }
  componentWillUnmount() { clearTimeout(this.timer) }
}
/** Låter något tona bort i stället för att bara försvinna. Barnet är en funktion som får veta om det är på väg bort. */
export class Shown extends Component {
  render({ when, ms = 300, children }) {
    if (when) { clearTimeout(this.timer); this.timer = 0; this.kept = children; return children(false) }
    if (!this.kept || calm.matches) return null
    this.timer ||= setTimeout(() => { this.kept = null; this.timer = 0; this.setState({}) }, ms)
    return this.kept(true)
  }
  componentWillUnmount() { clearTimeout(this.timer) }
}

const { PI, abs, cos, exp, max, min, sin, sqrt } = Math
/** En liten svärm av prickar som jobbar i chatten: en prick slår ut till ett klot som vrider sig, och ett ljus vandrar runt i det. */
export class Dots extends Component {
  componentDidMount() {
    const { size = 22, n = 18 } = this.props, sharp = 3, pen = this.el.getContext('2d'), mid = size * sharp / 2, wide = mid * .7
    const spots = Array.from({ length: n }, (_, i) => { const y = 1 - 2 * (i + .5) / n, a = i * PI * (3 - sqrt(5)); return [cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y), i * 2.4] })
    let from
    const draw = now => {
      from ??= now
      const t = calm.matches ? 2 : (now - from) / 1000, out = 1 - exp(-t * 6) * cos(t * 7), turn = t * 1.15, light = [cos(t * 2.6), sin(t * 1.7) * .8, sin(t * 2.6)]
      pen.clearRect(0, 0, mid * 2, mid * 2)
      for (const [x, y, z, own] of spots) {
        // Prickarna driver lite var för sig, som fåglar i en svärm.
        const far = out * (1 + .09 * sin(t * 2.3 + own)), px = x * cos(turn) + z * sin(turn), pz = z * cos(turn) - x * sin(turn), lit = max(0, px * light[0] + y * light[1] + pz * light[2]) ** 2, near = (pz + 1) / 2
        pen.globalAlpha = min(1, .16 + .3 * near + .7 * lit)
        pen.fillStyle = '#F4F4F4'
        pen.beginPath(); pen.arc(mid + px * wide * far, mid + y * wide * far, sharp * size / 22 * (.6 + .45 * near + .7 * lit), 0, 7); pen.fill()
      }
      if (!calm.matches) this.raf = requestAnimationFrame(draw)
    }
    this.raf = requestAnimationFrame(draw)
  }
  shouldComponentUpdate() { return false }
  componentWillUnmount() { cancelAnimationFrame(this.raf) }
  render({ size = 22 }) { return html`<canvas aria-hidden="true" ref=${el => { if (el) this.el = el }} width=${size * 3} height=${size * 3} style=${`display: block; flex: none; width: ${size}px; height: ${size}px`}></canvas>` }
}
/** Knappen längst ner till höger. Prata, skicka och stopp är samma knapp som gör om sig. */
export class Act extends Component {
  since = 0
  render({ at, talk, stop, small, label }) {
    if (at !== this.at) { this.at = at; this.since = Date.now() }
    const press = e => {
      if (at === 'skicka') return
      e.preventDefault()
      // Ett dubbeltryck på Skicka ska inte avbryta svaret.
      if (Date.now() - this.since < 320) return
      if (at === 'stopp') stop?.()
      if (at === 'prata') talk?.()
    }
    return html`<button class=${`akt ${at}${small ? ' smal' : ''}`} type=${at === 'skicka' ? 'submit' : 'button'} aria-label=${label ?? { prata: small ? 'Prata i stället' : 'Prata', skicka: 'Skicka', stopp: 'Avbryt svaret', vantar: 'Ett ögonblick' }[at]} onClick=${press}>
<span class="a-prata" aria-hidden="true"><svg width="18" height="18" viewBox="0 0 18 18" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M2 7v4" /><path d="M6.500 3.5v11" /><path d="M11.500 5.5v7" /><path d="M16 7.5v3" /></svg>${!small && 'Prata'}</span>
<span class="a-pil" aria-hidden="true"><${Up} /></span>
<span class="a-stopp" aria-hidden="true"><svg width="44" height="44" viewBox="0 0 44 44"><circle cx="22" cy="22" r="18.500" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-dasharray="26 91" /><rect x="16" y="16" width="12" height="12" rx="3.500" fill="currentColor" /></svg></span>
</button>`
  }
}

/** Skärmen går inte att rulla på något sätt, inte ens när ett fält långt ner får fokus. */
export const PAGE = 'position: absolute; inset: 0; box-sizing: border-box; overflow: clip; display: flex; flex-direction: column; background: #000; color: #F4F4F4'
/** Avståndet ovanför innehållet, som i designen men under telefonens egen kant. */
export const top = px => `calc(${px}px + var(--topp))`

/** En rad som växer när texten blir lång. Retur skickar. */
export class Grow extends Component {
  fit() { const el = this.el; if (!el) return; if (!this.props.value) { el.style.height = this.props.high + 'px'; return } el.style.height = 'auto'; el.style.height = Math.min(140, Math.max(this.props.high, el.scrollHeight)) + 'px' }
  componentDidMount() { this.fit() }
  componentDidUpdate(before) { if (before.value !== this.props.value) this.fit() }
  render({ label, value, input, submit, focus, high, style }) {
    return html`<textarea rows="1" aria-label=${label} placeholder=${label} value=${value} autocomplete="off" enterkeyhint="send" ref=${el => { this.el = el; if (focus) focus.current = el }} onInput=${e => input(e.target.value)}
      onKeyDown=${e => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); if (value.trim()) submit(value.trim()) } }}
      style=${`height: ${high}px; box-sizing: border-box; background: none; border: 0; outline: 0; resize: none; color: #F4F4F4; font-size: 17px; line-height: 22px; ${style}`}></textarea>`
  }
}

/** Fältet längst ner i flocken och i bottarnas chattar. */
export function Field({ label, value, input, submit, talk, stop, focus }) {
  const filled = !!value.trim()
  return html`<form class="falt" onSubmit=${e => { e.preventDefault(); if (filled) submit(value.trim()) }} style="display: flex; align-items: flex-end; margin: 0 10px 22px; padding: 7px 7px 7px 20px; background: #161616; border: 1px solid #2B2B2B; border-radius: 30px">
    <${Grow} label=${label} value=${value} input=${input} submit=${submit} focus=${focus} high=${44} style="flex: 1; min-width: 0; padding: 11px 0" />
    <${Act} small at=${filled ? 'skicka' : stop ? 'stopp' : 'prata'} talk=${talk} stop=${stop} />
  </form>`
}
/** Håller inne en rad för att få fler val. Raden kan ritas om medan fingret ligger kvar, så fingret hör inte till en viss omgång. */
let held, touched = null
const release = () => { clearTimeout(held); touched = null }
export const hold = run => ({
  onTouchStart: e => { const el = e.currentTarget; release(); touched = [e.touches[0].clientX, e.touches[0].clientY]; el.held = false; held = setTimeout(() => { el.held = true; run(el) }, 480) },
  onTouchMove: e => { if (touched && Math.hypot(e.touches[0].clientX - touched[0], e.touches[0].clientY - touched[1]) > 10) release() },
  onTouchEnd: release, onTouchCancel: release,
  onContextMenu: e => { e.preventDefault(); release(); run(e.currentTarget) }
})
