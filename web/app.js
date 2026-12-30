import { Component, html, render } from './lib/preact.js'
import { on, replace, tell } from './lib/brygga.js'
import { back, begin, here, listen, s } from './lib/lager.js'
import { Fagel, PAGE, top } from './lib/delar.js'
import { Chat } from './vyer/chatt.js'
import { Bot, Flock } from './vyer/flock.js'
import { NyBot } from './vyer/nybot.js'
import { Bild } from './vyer/bild.js'
import { Rost } from './vyer/rost.js'
import { Dator } from './vyer/dator.js'

const VIEWS = { chatt: Chat, flock: Flock, bot: Bot, nybot: NyBot, bild: Bild, rost: Rost, dator: Dator }

/** Innan telefonen är ihopkopplad med servern. */
const Koppla = () => html`<div class="skarm" style=${PAGE}>
<main style=${`flex: 1; display: flex; flex-direction: column; justify-content: center; padding: ${top(44)} 28px 90px`}>
<div style="display: flex; justify-content: center; border-bottom: 2px solid #F4F4F4"><${Fagel} shape="korp" tint="#F4F4F4" mood="vila" size=${148} /></div>
<h1 style="margin: 24px 0 0; font-size: 34px; line-height: 1.1; font-weight: 500; letter-spacing: -0.02em; text-align: center">Hugin hittar inte hem</h1>
<p role="status" style="margin: 10px 0 0; font-size: 17px; line-height: 1.45; color: #A6A6A6; text-align: center">${s.trouble || 'Telefonen behöver kopplas ihop med din server en gång. Öppna länken du får som notis, så är det klart.'}</p>
</main></div>`

class App extends Component {
  componentDidMount() { this.off = listen(() => this.setState({})); begin() }
  componentWillUnmount() { this.off() }
  // Dra från vänsterkanten för att gå tillbaka. Skärmen följer fingret.
  start = e => { const { clientX: x, clientY: y } = e.touches[0]; this.drag = x < 26 && s.view.length > 1 && e.touches.length === 1 ? { x, y, by: 0, at: Date.now(), el: this.host.firstElementChild } : null }
  move = e => {
    const d = this.drag
    if (!d) return
    const by = e.touches[0].clientX - d.x, off = Math.abs(e.touches[0].clientY - d.y)
    if (!d.on && off > 8 && off > by) { this.drag = null; return }
    // Sidan ska inte rulla medan man drar åt sidan.
    if (e.cancelable && by > off) e.preventDefault()
    if (!d.on) { if (by < 8) return; d.on = true; document.activeElement?.blur(); d.el.style.animation = 'none' }
    d.by = Math.max(0, by); d.el.style.transform = `translateX(${d.by}px)`
  }
  end = () => {
    const d = this.drag
    this.drag = null
    if (!d?.on) return
    const { el } = d, away = d.by > 110 || (d.by > 34 && d.by / (Date.now() - d.at) > .5)
    el.style.transition = 'transform .2s cubic-bezier(.2, .8, .2, 1)'
    el.style.transform = away ? 'translateX(100%)' : 'none'
    if (away) setTimeout(back, 170); else setTimeout(() => { el.style.transition = el.style.transform = '' }, 220)
  }
  render() {
    if (!s.ready) return null
    const at = here(), View = s.paired ? VIEWS[at.name] : Koppla
    return html`<div ref=${el => { if (el) this.host = el }} onTouchStart=${this.start} onTouchMove=${this.move} onTouchEnd=${this.end} onTouchCancel=${this.end} style="position: absolute; inset: 0; overflow: hidden"><div key=${s.paired ? s.view.length + at.name + (at.chat ?? '') : 'koppla'} class=${s.way} style="position: absolute; inset: 0"><${View} ...${at} /></div></div>`
  }
}

on('tangentbord', ({ upp }) => document.documentElement.classList.toggle('tangenter', upp))
const demo = new URLSearchParams(location.search).get('demo')
if (demo) replace((await import('./demo.js')).demo(demo, tell))
render(html`<${App} />`, document.getElementById('app'))
