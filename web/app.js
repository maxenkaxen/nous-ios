import { Component, html, render } from './lib/preact.js'
import { on, replace, tap, tell } from './lib/brygga.js'
import { back, begin, here, listen, s } from './lib/lager.js'
import { Fagel, PAGE, top } from './lib/delar.js'
import { Spring, Trail, calm, heading, pressing, scrollsAside } from './lib/rorelse.js'
import { Chat } from './vyer/chatt.js'
import { Bot, Flock } from './vyer/flock.js'
import { NyBot } from './vyer/nybot.js'
import { Bild } from './vyer/bild.js'
import { Rost } from './vyer/rost.js'
import { Dator } from './vyer/dator.js'

/** Innan telefonen är ihopkopplad med servern. */
const Koppla = () => html`<div class="skarm" style=${PAGE}>
<main style=${`flex: 1; display: flex; flex-direction: column; justify-content: center; padding: ${top(44)} 28px 90px`}>
<div style="display: flex; justify-content: center; border-bottom: 2px solid #F4F4F4"><${Fagel} shape="korp" tint="#F4F4F4" mood="vila" size=${148} /></div>
<h1 style="margin: 24px 0 0; font-size: 34px; line-height: 1.1; font-weight: 500; letter-spacing: -0.02em; text-align: center">Hugin hittar inte hem</h1>
<p role="status" style="margin: 10px 0 0; font-size: 17px; line-height: 1.45; color: #A6A6A6; text-align: center">${s.trouble || 'Telefonen behöver kopplas ihop med din server en gång. Öppna länken du får som notis, så är det klart.'}</p>
</main></div>`

const VIEWS = { chatt: Chat, flock: Flock, bot: Bot, nybot: NyBot, bild: Bild, rost: Rost, dator: Dator, koppla: Koppla }

/** Hur två skärmar byter plats. Samtalet kommer underifrån, en bot tonar fram runt sin fågel och resten glider åt sidan. */
const kind = (way, over) => over.name === 'rost' ? ['djup', 'lyft'] : way === 'fram' && over.lands ? ['tonad', 'ton'] : ['under', 'sida']

class App extends Component {
  spring = new Spring(x => this.place(x), 300, 34)
  componentDidMount() { this.off = listen(() => this.setState({})); begin() }
  componentWillUnmount() { this.off() }

  // Dra åt höger för att gå tillbaka. Skärmen följer fingret, och den man kom från syns bakom.
  start = e => {
    this.drag = null
    if (s.view.length < 2 || here().name === 'chatt' || !s.paired || e.touches.length > 1 || this.gone || this.spring.raf) return
    const { clientX: x, clientY: y } = e.touches[0]
    this.drag = { x, y, from: e.target, edge: x < 30, trail: new Trail() }
  }
  move = e => {
    const d = this.drag
    if (!d) return
    const { clientX: x, clientY: y } = e.touches[0], by = x - d.x
    if (!d.on) {
      const way = heading(by, y - d.y), free = by > 0 && !e.target.closest?.('.ruta') && (d.edge || !scrollsAside(d.from, this.host, by)) && !String(getSelection())
      if (way === 'hojd' || (way && !free)) { this.drag = null; return }
      if (free && by > Math.abs(y - d.y) && e.cancelable) e.preventDefault()
      if (!way) return
      d.on = true; d.x = x; this.peek = true
      document.activeElement?.blur()
      this.setState({}, () => this.place(this.spring.x))
    }
    if (e.cancelable) e.preventDefault()
    d.trail.add(e.timeStamp, x)
    this.spring.set(Math.max(0, x - d.x))
  }
  end = e => {
    const d = this.drag
    this.drag = null
    if (!d?.on) return
    const v = d.trail.speed(e.timeStamp), away = Math.abs(v) > 300 ? v > 0 : this.spring.x > innerWidth * .4
    if (away) tap('val')
    this.spring.to(away ? innerWidth * 1.15 : 0, v, () => { if (away) back(); s.way = ''; this.peek = false; this.setState({}, () => this.place(0)) }, away ? innerWidth : 0)
  }
  place(x) {
    const all = this.host?.children, over = all?.[all.length - 1], under = all?.length > 1 ? all[0] : null, p = x / innerWidth
    if (!over) return
    over.style.opacity = ''; over.style.transform = x ? `translate3d(${x}px, 0, 0)` : ''; over.classList.toggle('ror', !!x)
    if (under) { under.style.transform = x ? `translate3d(${(p - 1) * 26}%, 0, 0)` : ''; under.style.opacity = x ? .45 + .55 * p : '' }
  }

  /** Skärmarna som syns: den man är på, och den man kommer från så länge bytet pågår. */
  shown() {
    const stack = s.paired ? s.view : [{ name: 'koppla' }], at = stack.length - 1, now = { key: stack[at].nr ?? at + stack[at].name, view: stack[at] }, before = this.now
    if (before && before.key !== now.key) {
      clearTimeout(this.timer)
      this.gone = null
      if (s.way && !calm.matches) {
        const fram = s.way === 'fram', [under, over] = kind(s.way, fram ? now.view : before.view)
        now.kind = fram ? `in-${over}` : `in-${under}`
        this.gone = { ...before, fram, kind: fram ? `ut-${under}` : `ut-${over}` }
        this.timer = setTimeout(() => { this.gone = this.now.kind = null; this.setState({}) }, 480)
      }
      s.way = ''
      this.now = now
    } else this.now = { ...now, kind: before?.kind }
    if (this.peek && at > 0) return [{ key: stack[at - 1].nr ?? at - 1 + stack[at - 1].name, view: stack[at - 1], away: true }, this.now]
    if (!this.gone) return [this.now]
    const gone = { ...this.gone, away: true }
    return gone.fram ? [gone, this.now] : [this.now, gone]
  }
  render() {
    if (!s.ready) return null
    return html`<div ref=${el => { if (el) this.host = el }} onTouchStart=${this.start} onTouchMove=${this.move} onTouchEnd=${this.end} onTouchCancel=${this.end} style="position: absolute; inset: 0; overflow: hidden">${this.shown().map(({ key, view, kind, away }) => { const View = VIEWS[view.name]; return html`<div key=${key} class=${'vy ' + (kind ?? '')} inert=${!!away} aria-hidden=${away ? 'true' : undefined}><${View} ...${view} /></div>` })}</div>`
  }
}

on('tangentbord', ({ upp }) => document.documentElement.classList.toggle('tangenter', upp))
pressing()
const demo = new URLSearchParams(location.search).get('demo')
if (demo) replace((await import('./demo.js')).demo(demo, tell))
render(html`<${App} />`, document.getElementById('app'))
