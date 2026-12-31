import { Component, html } from './preact.js'
import { calm } from './rorelse.js'
import { settle } from './tangent.js'

/** Chattens innehåll. Det glider ner när något kommer, om man inte har rullat upp för att läsa.
 *  Med `asked` hamnar en ny fråga överst i stället, och svaret skrivs under den medan man läser i lugn och ro. */
export class Scroll extends Component {
  near = true; follow = !this.props.asked; state = { below: false }
  get end() { return this.el.scrollHeight - this.el.clientHeight }
  stop() { cancelAnimationFrame(this.raf); this.raf = 0 }
  down() { this.stop(); this.el.scrollTop = this.el.scrollHeight }
  /** Ner till slutet, eller tills den nya frågan ligger överst, även om svaret redan hinner växa förbi. */
  goal() { return this.aim ? Math.min(this.end, this.aim.offsetTop - 12) : this.end }
  glide = aim => {
    this.near = true; this.aim = aim ?? null
    if (calm.matches) { this.el.scrollTop = this.goal(); return }
    if (this.raf) return
    let at = this.el.scrollTop, last
    const step = now => {
      // Tangentbordet kan ha flyttat på allt sedan sist.
      if (Math.abs(this.el.scrollTop - at) > 2) at = this.el.scrollTop
      const dt = Math.min(.034, last ? (now - last) / 1000 : .008), left = this.goal() - at
      last = now; at += left * (1 - Math.exp(-dt * 11)); this.el.scrollTop = at
      this.raf = Math.abs(left) > .7 ? requestAnimationFrame(step) : (this.el.scrollTop = this.goal(), 0)
    }
    this.raf = requestAnimationFrame(step)
  }
  room() { this.el.style.setProperty('--rum', this.el.clientHeight - 32 + 'px') }
  look() { const below = this.end - this.el.scrollTop > 70 && !this.raf; if (below !== this.state.below) this.setState({ below }) }
  /** Kommer man från sökningen visas just det meddelandet, så fort det är hämtat. */
  seek() {
    const { find, found } = this.props, hit = find && this.all.querySelector(`[data-m="${CSS.escape(find)}"]`)
    if (!hit) return !!find
    this.stop(); this.near = this.follow = false
    this.el.scrollTop += hit.getBoundingClientRect().top - this.el.getBoundingClientRect().top - 64
    hit.classList.add('hittad'); setTimeout(() => hit.classList.remove('hittad'), 2000)
    found?.()
    return true
  }
  /** En ny fråga lyfter från fältet, var det än var när man skickade. */
  lift() { this.el.style.setProperty('--stig', this.el.clientHeight + 'px') }
  componentDidMount() {
    this.room(); this.lift(); this.down(); this.seek()
    // Är det redan på väg till slutet fortsätter det från samma avstånd.
    settle.set(this.el, left => { this.room(); if (this.raf) this.el.scrollTop = this.end - left; else if (this.near) this.down() })
    this.size = new ResizeObserver(all => {
      // Tangentbordet kom upp, eller så blev svaret längre.
      const pane = all.some(e => e.target === this.el)
      if (pane) this.room()
      if (!this.raf && this.near && (pane || this.follow)) this.down()
      this.heard()
    })
    this.size.observe(this.el); this.size.observe(this.all)
  }
  componentDidUpdate(before) {
    const { id, mark, asked, jump } = this.props
    if (this.seek()) return
    if (before.id !== id && before.id) { this.near = true; this.follow = !asked; this.down() }
    else if (asked && before.asked !== asked) { this.follow = this.touched = false; this.lift(); this.glide(this.all.lastElementChild) }
    else if (this.follow && before.mark !== mark && (this.near || jump)) this.glide()
  }
  componentWillUnmount() { this.stop(); this.size.disconnect() }
  heard = () => { if (this.raf) return; this.near = this.end - this.el.scrollTop < 90; if (this.touched) this.follow = this.near; this.look() }
  // Man kommer ner från tangentbordet genom att trycka eller dra ovanför fältet.
  // Ett tryck eller ett långt tryck är inte att rulla, så då glider frågan klart och ligger kvar överst.
  begin = e => { this.at = e.touches[0].clientY }
  move = e => { const by = Math.abs(e.touches[0].clientY - this.at); if (by > 6) { this.stop(); this.touched = true } if (by > 24) document.activeElement?.blur() }
  render({ children, style }, { below }) {
    return html`<div style="position: relative; flex: 1; min-height: 0; overflow: hidden; display: flex; flex-direction: column"><main ref=${el => { if (el) this.el = el }} onScroll=${this.heard} onTouchStart=${this.begin} onTouchMove=${this.move} onClick=${e => { if (!e.target.closest('button, a') && !String(getSelection())) document.activeElement?.blur() }} style="flex: 1; min-height: 0; overflow-y: auto; touch-action: pan-y"><div ref=${el => { if (el) this.all = el }} style=${`min-height: 100%; box-sizing: border-box; display: flex; flex-direction: column; ${style}`}>${children}</div></main>
<button class=${'ner' + (below ? ' syns' : '')} aria-label="Till slutet" aria-hidden=${!below} tabindex=${below ? 0 : -1} onClick=${() => { this.follow = true; this.glide() }}><svg aria-hidden="true" width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 3v12M4 10l5 5 5-5" /></svg></button></div>`
  }
}
