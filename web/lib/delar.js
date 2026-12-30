import { Component, html, createContext } from './preact.js'
import { Fagel as Bird } from './fagel.js'
import { IKONER } from './former.js'

/** Fågeln i designen, inuti sidan. Den byter form och läge av sig själv när något ändras. */
export class Fagel extends Component {
  componentDidMount() { this.bird = new Bird(this.host, this.look(this.props)) }
  look({ shape, tint, mood, size }) { return { shape, tint, mood: mood ?? 'vila', size } }
  shouldComponentUpdate(next) {
    const now = this.look(next), before = this.look(this.props)
    if (Object.keys(now).some(k => now[k] !== before[k])) this.bird?.set(now)
    return next.size !== this.props.size
  }
  componentWillUnmount() { this.bird?.destroy(); this.bird = null }
  render({ size }) { return html`<span aria-hidden="true" ref=${el => { if (el) this.host = el }} style=${`display: block; flex: none; width: ${size}px; height: ${size}px`}></span>` }
}

/** Ett steg med sin lilla ikon. Bara det som pågår rör sig. */
export const Step = ({ k, t, on }) => html`<li style=${`display: flex; align-items: center; gap: 10px; font-size: 15px; line-height: 1.35; color: ${on ? '#F4F4F4' : '#A6A6A6'}`}><svg class=${'ikon' + (on ? '' : ' still')} aria-hidden="true" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" style="flex: none">${(IKONER[k] ?? IKONER.penna).map(([d, c]) => html`<path class=${c} d=${d} />`)}</svg><span style="min-width: 0; overflow-wrap: anywhere">${t}</span></li>`
/** `steps` är [ikon, text]. Med `run` pågår det sista. */
export const Steps = ({ steps, run }) => html`<ul style="list-style: none; display: flex; flex-direction: column; gap: 8px; margin: 0; padding: 0">${steps.map(([k, t], i) => html`<${Step} key=${i} k=${k} t=${t} on=${!!run && i === steps.length - 1} />`)}</ul>`

const icon = (size, box, width, paths) => ({ s = size } = {}) => html`<svg aria-hidden="true" width=${s} height=${s} viewBox=${`0 0 ${box} ${box}`} fill="none" stroke="currentColor" stroke-width=${width} stroke-linecap="round" stroke-linejoin="round">${paths}</svg>`
export const Back = icon(22, 22, 1.9, html`<path d="M13.500 4 6.5 11l7 7" />`)
export const Up = icon(20, 20, 2.2, html`<path d="M10 16.5v-13M4.500 9 10 3.5 15.5 9" />`)
export const Voice = icon(22, 22, 2, html`<path d="M3 9v4M7 6v10M11 3v16M15 6v10M19 9v4" />`)
export const Screen = icon(22, 22, 1.7, html`<path d="M2.500 4h17v11.500h-17ZM7.500 19h7M11 15.5V19" />`)
export const Halt = () => html`<svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" fill="currentColor"><rect x="5" y="5" width="10" height="10" rx="2.5" /></svg>`
export const Edit = ({ s = 20 }) => html`<svg aria-hidden="true" width=${s} height=${s} viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M10 4H6a2.500 2.5 0 0 0-2.500 2.5V16A2.500 2.5 0 0 0 6 18.5h9.500A2.500 2.5 0 0 0 18 16v-4" /><path d="m9 13 .5-2.8L16.700 3a1.600 1.6 0 0 1 2.3 2.3l-7.200 7.2L9 13Z" /></svg>`
export const Picture = ({ s = 19 }) => html`<svg aria-hidden="true" width=${s} height=${s} viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><rect x="3" y="3" width="14" height="14" rx="3.5" /><path d="m3.500 14 4-4 3.500 3.5 2-2 3.500 3.5" /><circle cx="12.8" cy="7.3" r="1.2" /></svg>`

export const PAGE = 'position: absolute; inset: 0; box-sizing: border-box; overflow: hidden; display: flex; flex-direction: column; background: #000; color: #F4F4F4'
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
    ${filled ? html`<button type="submit" aria-label="Skicka" style="flex: none; width: 44px; height: 44px; display: grid; place-items: center; background: #F4F4F4; color: #000; border: 0; border-radius: 22px; padding: 0"><${Up} /></button>`
    : stop ? html`<button type="button" aria-label="Avbryt svaret" onClick=${stop} style="flex: none; width: 44px; height: 44px; display: grid; place-items: center; background: #333333; border: 0; border-radius: 22px; padding: 0"><${Halt} /></button>`
    : html`<button type="button" aria-label="Prata i stället" onClick=${talk} style="flex: none; width: 44px; height: 44px; display: grid; place-items: center; background: #333333; border: 0; border-radius: 22px; padding: 0"><${Voice} /></button>`}
  </form>`
}
/** Håller inne en rad för att få fler val. */
export function hold(run) {
  let timer, at
  const stop = () => clearTimeout(timer)
  return {
    onTouchStart: e => { const el = e.currentTarget; at = [e.touches[0].clientX, e.touches[0].clientY]; el.held = false; timer = setTimeout(() => { el.held = true; run() }, 480) },
    onTouchMove: e => { if (Math.hypot(e.touches[0].clientX - at[0], e.touches[0].clientY - at[1]) > 10) stop() },
    onTouchEnd: stop, onTouchCancel: stop,
    onContextMenu: e => { e.preventDefault(); stop(); run() }
  }
}
