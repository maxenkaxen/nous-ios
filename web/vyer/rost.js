import { Component, html } from '../lib/preact.js'
import { call, on } from '../lib/brygga.js'
import { ROSTER, rostfjader } from '../lib/former.js'
import { PAGE, top } from '../lib/delar.js'
import { back, botOf, changed, groupOf, halt, keep, look, modeNow, s, send, uuid } from '../lib/lager.js'
import { sentences } from '../lib/text.js'

const round = (bg, ink) => `width: 60px; height: 60px; display: grid; place-items: center; border: 0; border-radius: 30px; padding: 0; background: ${bg}; color: ${ink}`
const spot = 'width: 84px; display: flex; flex-direction: column; align-items: center; gap: 8px; font-size: 14px; color: #B4B4B4'

/** Samtalet. Telefonen lyssnar och talar, och här bestäms vems tur det är: lyssnar, tänker eller talar. */
export class Rost extends Component {
  state = { muted: false, paused: false, phase: 'lyssnar', heard: '', line: '', trouble: '' }
  clock = 1.3; level = 0; loud = 0; asked = null; told = 0; waiting = new Set()

  get chat() { return this.props.chat ?? s.chat }
  get waits() { const { chat } = this; return botOf(chat) && chat !== 'hugin' ? look(chat).name + ' tänker' : modeNow().doing }
  componentDidMount() {
    this.calm = matchMedia('(prefers-reduced-motion: reduce)')
    this.offs = [
      on('hor', ({ text, slut }) => this.hear(text, slut)), on('niva', ({ v }) => { this.level = v }),
      on('sager', ({ id }) => { const page = this.lines?.get(id); if (page) this.setState({ line: page.join(' ') }) }),
      on('sagt', ({ id }) => { this.waiting.delete(id); this.next() }),
      on('rostfel', ({ why }) => { this.waiting.clear(); this.setState({ trouble: why, phase: 'lyssnar' }) })
    ]
    this.lines = new Map()
    const { say } = this.props
    if (say) {
      const before = (s.threads[this.chat] ?? []).findLast(m => m.role === 'du')
      this.setState({ heard: before?.text ?? '', phase: 'talar' })
      this.speak(sentences(say))
    } else this.listen()
    this.tick = now => {
      const dt = this.last ? Math.min(.05, (now - this.last) / 1000) : 0
      this.last = now
      if (!this.state.paused) { this.loud += (this.level - this.loud) * Math.min(1, dt * 9); if (!this.calm.matches) this.clock += dt * (.35 + .75 * this.loud) ; this.draw() }
      this.raf = requestAnimationFrame(this.tick)
    }
    this.draw(); this.raf = requestAnimationFrame(this.tick)
  }
  componentWillUnmount() { cancelAnimationFrame(this.raf); for (const off of this.offs) off(); call('rost', { do: 'sluta' }) }
  /** Rösten bestämmer hur långt strålarna når. När det är tyst andas fjädern. */
  draw() { this.barbs?.setAttribute('d', rostfjader(this.clock, s.voice, Math.min(1, .3 + .12 * Math.sin(this.clock * 1.7) + .75 * this.loud))) }

  async listen() {
    this.lines.clear(); this.page = null; this.told = 0; this.asked = null
    this.setState({ phase: 'lyssnar' })
    const { why } = await call('rost', { do: 'lyssna' }) ?? {}
    this.setState({ trouble: why ?? '' })
  }
  hear(text, over) {
    if (this.state.phase !== 'lyssnar' || this.state.paused) return
    this.setState({ heard: text, line: '', trouble: '' })
    if (!over || !text.trim()) return
    if (!this.chat) { s.chat = uuid(); s.drafts[s.chat] = '' }
    call('kann', { kind: 'latt' })
    this.lines.clear(); this.page = null; this.told = 0
    this.asked = send(this.chat, text.trim(), { talk: true })
    this.setState({ phase: 'tänker' })
  }
  // Korta meningar som hör ihop visas samtidigt, så att texten inte hoppar för varje mening.
  speak(list) {
    for (const text of list) { const id = 'm' + ++this.told + '-' + uuid().slice(0, 6); if (!this.page || this.page.join(' ').length + text.length > 150) this.page = []; this.page.push(text); this.lines.set(id, this.page); this.waiting.add(id); call('rost', { do: 'sag', id, text, voice: ROSTER[s.voice].name }) }
  }
  // Varje färdig mening sägs direkt, medan resten ännu skrivs.
  componentDidUpdate() {
    if (!this.asked) return
    const thread = s.threads[this.chat] ?? [], at = thread.findIndex(m => m.id === this.asked), run = s.runs[this.chat], mine = thread.slice(at + 1).findLast(m => m.role === 'nous')
    if (thread[at]?.failed) { this.asked = null; return this.setState({ trouble: thread[at].failed, phase: 'lyssnar' }, () => this.listen()) }
    const over = !!mine && !run, text = mine ? mine.text || mine.fault || mine.cards?.[0]?.title || '' : run?.text ?? '', all = sentences(text, over)
    if (all.length > this.told) { if (this.state.phase !== 'talar') this.setState({ phase: 'talar' }); this.speak(all.slice(this.told)) }
    if (over) { this.asked = null; this.next() }
  }
  /** Allt är sagt, och då är det din tur igen. */
  next() { if (!this.asked && !this.waiting.size && this.state.phase !== 'lyssnar') this.listen() }
  /** Ett tryck på fjädern avbryter, så att man slipper vänta ut svaret. */
  cut = () => {
    if (this.state.phase === 'lyssnar' || this.state.paused) return
    call('kann', { kind: 'latt' }); call('rost', { do: 'tyst' })
    if (this.asked) halt(this.chat)
    this.asked = null; this.waiting.clear(); this.listen()
  }
  mute = () => { const muted = !this.state.muted; call('kann', { kind: 'val' }); call('rost', { do: muted ? 'dov' : 'hor' }); this.setState({ muted }) }
  pause = () => { const paused = !this.state.paused; call('kann', { kind: 'val' }); call('rost', { do: paused ? 'paus' : 'fortsatt' }); this.setState({ paused }) }

  render(_, { muted, paused, phase, heard, line, trouble }) {
    const shown = paused ? 'Pausad. Tryck på Fortsätt så tar jag vid där jag slutade.' : trouble || (phase !== 'lyssnar' && !line ? this.waits : line || (muted ? 'Jag hör dig inte nu. Tryck på Slå på.' : heard ? '' : 'Jag lyssnar.'))
    return html`<div class="skarm" style=${PAGE}>
<header style=${`display: flex; justify-content: center; gap: 4px; padding: ${top(44)} 12px 0`}>
${ROSTER.map((v, i) => html`<button key=${v.name} onClick=${() => { s.voice = i; call('kann', { kind: 'val' }); call('rost', { do: 'rost', voice: v.name }); keep(); changed() }} aria-pressed=${i === s.voice} style=${`height: 44px; padding: 0 18px; border: 0; border-radius: 22px; font-size: 16px; font-weight: 500; background: ${i === s.voice ? '#262626' : 'transparent'}; color: ${i === s.voice ? '#F4F4F4' : '#9A9A9A'}`}>${v.name}</button>`)}
</header>
<svg role="img" aria-label="En fjäder som rör sig med rösten" width="100%" height="440" viewBox="0 0 390 440" onClick=${this.cut} style="display: block; flex: 0 1 440px; min-height: 200px"><g fill="none" stroke-linecap="round"><path ref=${el => { this.barbs = el }} stroke=${paused ? '#6A6A6A' : '#A9B8FF'} stroke-width="1.3" /><path d="M195 426V44" stroke="#F4F4F4" stroke-width="2.2" /></g></svg>
<main style="flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column; gap: 12px; padding: 6px 28px 12px; text-align: center">
<p style="margin: 0; font-size: 16px; line-height: 1.4; color: #9A9A9A">${heard}</p>
<p aria-live="polite" style="margin: 0; font-size: 23px; line-height: 1.32; font-weight: 500; letter-spacing: -0.012em; text-wrap: balance"><span key=${shown} class="ny" style="display: block">${shown}</span></p>
</main>
<footer style="display: flex; align-items: flex-start; justify-content: space-between; padding: 0 34px 30px">
<div style=${spot}><button aria-label=${muted ? 'Slå på' : 'Tysta mig'} aria-pressed=${muted} onClick=${this.mute} style=${round(muted ? '#A9B8FF' : '#1F1F1F', muted ? '#000' : '#F4F4F4')}><svg aria-hidden="true" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><rect x="9" y="3" width="6" height="11" rx="3" /><path d="M5.500 11.5a6.500 6.5 0 0 0 13 0M12 18v3" />${muted && html`<path d="M4 4l16 16" />`}</svg></button><span>${muted ? 'Slå på' : 'Tysta mig'}</span></div>
<div style=${spot}><button aria-label=${paused ? 'Fortsätt' : 'Pausa'} onClick=${this.pause} style=${round('#1F1F1F', '#F4F4F4')}>${paused ? html`<svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" fill="currentColor"><path d="M7 4.2v13.600a.8.8 0 0 0 1.2.7l10.600-6.8a.8.8 0 0 0 0-1.4L8.200 3.5a.8.8 0 0 0-1.2.7Z" /></svg>` : html`<svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" stroke="currentColor" stroke-width="3" stroke-linecap="round"><path d="M7.500 5v12M14.500 5v12" /></svg>`}</button><span>${paused ? 'Fortsätt' : 'Pausa'}</span></div>
<div style=${spot}><button aria-label="Avsluta samtalet" onClick=${back} style=${round('#F4F4F4', '#000')}><svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" stroke="#000" stroke-width="2.4" stroke-linecap="round"><path d="m5 5 12 12M17 5 5 17" /></svg></button><span>Avsluta</span></div>
</footer>
</div>`
  }
}
