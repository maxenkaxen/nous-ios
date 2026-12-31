import { Component, html } from './preact.js'
import { tap } from './brygga.js'
import { Spring, Trail, heading, past, scrollsAside } from './rorelse.js'

/** Sidochattarna ligger bakom chatten. Man drar fram dem var som helst på skärmen, och sidan följer fingret. */
export class Drawer extends Component {
  state = { open: false, live: false, ready: false }
  wide = Math.min(326, innerWidth - 62)
  spring = new Spring(x => this.place(x))
  componentDidMount() { this.place(0); this.later = setTimeout(() => this.setState({ ready: true }), 700) }
  componentWillUnmount() { clearTimeout(this.later); this.spring.stop() }
  componentDidUpdate(were, before) {
    if (before.ready !== this.state.ready) this.place(this.spring.x)
    // En genväg går förbi menyn.
    if (were.visits !== this.props.visits && this.spring.x > .5) this.close()
  }
  place(x) {
    const { page, nav, veil, host, wide } = this, shut = x < .5, p = Math.max(0, x / wide)
    if (!page) return
    // Från full bredd smalnar menyn av i takt med sidan.
    if (this.full) this.broad = true; else if (x <= wide) this.broad = false
    page.style.transform = shut ? '' : `translate3d(${x}px, 0, 0)`
    page.style.borderRadius = shut ? '' : '44px'
    veil.style.opacity = Math.min(1, p)
    veil.style.visibility = shut ? 'hidden' : 'visible'
    host.style.setProperty('--oppen', Math.min(1, p).toFixed(3))
    if (!nav) return
    nav.style.visibility = shut ? 'hidden' : 'visible'
    nav.style.opacity = .3 + .7 * Math.min(1, p)
    // Långt utanför skärmen vilar fåglarna.
    nav.style.transform = shut ? 'translate3d(-110%, 0, 0)' : `translate3d(${((this.broad ? Math.min(1, p) : p) - 1) * 84}px, 0, 0)`
    nav.style.width = (this.broad ? Math.max(wide, Math.min(x, innerWidth)) : wide) + 'px'
  }
  turn(open, v = 0) { this.full = false; if (open) document.activeElement?.blur(); this.setState({ open, live: true, ready: true }, () => this.spring.to(open ? this.wide : 0, v, () => this.setState({ live: open }))) }
  /** Sökningen får hela skärmen. Då åker sidan ut åt höger, och menyn blir lika bred som telefonen. */
  widen = full => { if (!!this.full === full) return; this.full = full; this.spring.to(full ? innerWidth + 2 : this.wide, 0) }
  open = () => this.turn(true)
  close = () => this.turn(false)
  /** Går man vidare från menyn är den stängd när man kommer tillbaka. */
  left = () => setTimeout(() => { if (this.host.isConnected) this.close() }, 480)

  start = e => {
    this.drag = null
    if (e.touches.length > 1 || this.full) return
    const { clientX: x, clientY: y } = e.touches[0], caught = !!this.spring.raf
    // Man kan fånga sidan medan den är på väg.
    if (caught) this.spring.stop()
    this.drag = { x, y, was: this.spring.x, caught, from: e.target, trail: new Trail() }
  }
  move = e => {
    const d = this.drag
    if (!d) return
    const { clientX: x, clientY: y } = e.touches[0], by = x - d.x
    if (!d.on) {
      const way = heading(by, y - d.y), mine = by > 0 ? true : d.was > .5
      if (way === 'hojd' || (way && (!mine || scrollsAside(d.from, this.host, by) || String(getSelection())))) { this.drag = null; if (d.caught) this.settle(0); return }
      if (mine && Math.abs(by) > Math.abs(y - d.y) && e.cancelable && !scrollsAside(d.from, this.host, by)) e.preventDefault()
      if (!way) return
      d.on = true; d.x = x
      document.activeElement?.blur()
      if (!this.state.live) this.setState({ ready: true, live: true })
    }
    if (e.cancelable) e.preventDefault()
    const to = d.was + x - d.x
    d.trail.add(e.timeStamp, x)
    this.spring.set(to > this.wide ? past(to, this.wide) : Math.max(0, to))
  }
  end = e => {
    const d = this.drag
    this.drag = null
    if (d && (d.on || d.caught)) this.settle(d.on ? d.trail.speed(e.timeStamp) : 0, d.on ? d.was > this.wide / 2 : null)
  }
  /** En tredjedel av vägen räcker, åt vilket håll man än drar. */
  settle(v, was = null) {
    const open = Math.abs(v) > 240 ? v > 0 : this.spring.x > this.wide * (was === null ? .5 : was ? .7 : .3)
    if (was !== null && open !== was) tap('val')
    this.turn(open, v)
  }
  render({ menu: Menu, children }, { open, live, ready }) {
    return html`<div ref=${el => { if (el) this.host = el }} onTouchStart=${this.start} onTouchMove=${this.move} onTouchEnd=${this.end} onTouchCancel=${this.end} style="position: absolute; inset: 0; overflow: hidden; background: #0E0E0E">
${ready && html`<nav aria-label="Meny" ref=${el => { this.nav = el }} style=${`position: absolute; left: 0; top: 0; bottom: 0; width: ${this.wide}px; visibility: hidden; will-change: transform, opacity`}><${Menu} live=${live} close=${this.close} left=${this.left} widen=${this.widen} /></nav>`}
<div class="sida" ref=${el => { if (el) this.page = el }} style="position: absolute; inset: 0; overflow: hidden; background: #000; box-shadow: 0 0 0 1px #242424; will-change: transform">
<div inert=${open} style="position: absolute; inset: 0">${children(this.open)}</div>
<button class="slapp" aria-label="Stäng menyn" ref=${el => { if (el) this.veil = el }} onClick=${this.close} style="position: absolute; inset: 0; z-index: 6; width: 100%; background: rgba(0, 0, 0, .5); border: 0; opacity: 0; visibility: hidden"></button>
</div></div>`
  }
}

/** Ett blad som kommer underifrån. Dra ner det eller tryck ovanför för att stänga. */
export class Sheet extends Component {
  spring = new Spring(y => this.place(y), 380, 32)
  high = 400
  componentDidUpdate(before) {
    const { open } = this.props
    if (open && !before.open) { this.high = this.box.offsetHeight; if (!this.spring.raf) this.spring.set(this.high); this.spring.to(0) }
    if (!open && before.open) this.spring.to(this.high * 1.15, this.v ?? 0, () => { this.gone = true; this.setState({}) }, this.high)
    this.v = 0
  }
  place(y) { if (!this.box) return; this.box.style.transform = `translate3d(0, ${y}px, 0)`; this.veil.style.opacity = Math.max(0, Math.min(1, 1 - y / this.high)) }
  start = e => { this.spring.stop(); this.drag = { y: e.touches[0].clientY, was: this.spring.x, trail: new Trail() } }
  move = e => {
    const d = this.drag, y = e.touches[0].clientY
    if (!d || (!d.on && Math.abs(y - d.y) < 6)) return
    // Ryms inte allt går listan att rulla, och arket följer fingret först när den är överst.
    const list = !d.on && e.target.closest?.('.rulle')
    if (list && list.scrollHeight > list.clientHeight + 1 && (y < d.y || list.scrollTop > 0)) { this.drag = null; return }
    if (e.cancelable) e.preventDefault()
    if (!d.on) { d.on = true; d.y = y }
    d.trail.add(e.timeStamp, y)
    const to = d.was + y - d.y
    this.spring.set(to < 0 ? past(to, 0) : to)
  }
  end = e => { const d = this.drag; this.drag = null; if (!d) return; const v = d.on ? d.trail.speed(e.timeStamp) : 0; if (d.on && (v > 420 || (v > -200 && this.spring.x > this.high * .35))) { this.v = v; this.props.close() } else this.spring.to(0, v) }
  render({ open, close, label, children }) {
    if (open) this.gone = false
    if (this.gone !== false) return null
    return html`<div class="duk" style=${`position: absolute; inset: 0; z-index: 8; display: flex; flex-direction: column; justify-content: flex-end; pointer-events: ${open ? 'auto' : 'none'}`}>
<button class="slapp" aria-label="Stäng" ref=${el => { if (el) this.veil = el }} onClick=${close} style="position: absolute; inset: 0; width: 100%; background: rgba(0, 0, 0, .72); border: 0; opacity: 0"></button>
<section aria-label=${label} ref=${el => { this.box = el }} onTouchStart=${this.start} onTouchMove=${this.move} onTouchEnd=${this.end} onTouchCancel=${this.end} style="position: relative; margin-bottom: -60px; padding: 10px 12px 90px; background: #161616; border-radius: 28px 28px 0 0; transform: translateY(100%)">
<span aria-hidden="true" style="display: block; width: 36px; height: 4px; margin: 0 auto 14px; border-radius: 2px; background: #3A3A3A"></span>${children}</section></div>`
  }
}
