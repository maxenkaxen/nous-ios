import { Component, html } from '../lib/preact.js'
import { call, get, post } from '../lib/brygga.js'
import { Back, Fagel, PAGE, Steps, top } from '../lib/delar.js'
import { back, look, refresh, s } from '../lib/lager.js'

const MARK = '\u200b', STATUS = { behover: n => n + ' behöver dig', du: () => 'Du styr nu', kor: n => n + ' jobbar', klar: n => n + ' är klar', ledig: () => 'Ledig just nu' }
const MOOD = { behover: 'fragar', du: 'lyssnar', kor: 'jobbar', klar: 'klar', ledig: 'sover' }

/** Flockens dator. Bilden av sidan kommer från servern, och trycken går tillbaka dit. */
export class Dator extends Component {
  state = { pc: null, picture: '', trouble: '', busy: false, spot: null }
  there = true; seen = 0; nr = 0; line = Promise.resolve()
  componentDidMount() { this.bot = this.props.bot; this.follow() }
  componentWillUnmount() { this.there = false; refresh() }
  async follow() {
    while (this.there) {
      try {
        const pc = await get(`dator${this.bot ? '/' + this.bot : ''}?efter=${this.seen}&bild=${this.nr}`)
        if (!this.there) return
        const { bild, version } = pc
        this.seen = version
        if (pc.bot !== this.state.pc?.bot) this.nr = 0
        if (bild) this.nr = pc.nr
        this.setState({ pc, trouble: '', ...(bild ? { picture: bild.startsWith('data:') ? bild : 'data:image/jpeg;base64,' + bild } : pc.bot !== this.state.pc?.bot && { picture: '' }) })
      } catch (error) { if (!this.there) return; this.setState({ trouble: error.message }); await new Promise(done => setTimeout(done, 2500)) }
      // Ungefär sex bilder i sekunden räcker, och sparar batteri.
      await new Promise(done => setTimeout(done, s.active ? 140 : 2000))
    }
  }
  act = async what => {
    if (this.state.busy) return
    call('kann', { kind: 'latt' }); this.setState({ busy: true }); this.field?.blur()
    try { const pc = await post(`dator/${this.state.pc.bot}/${what}`); this.setState({ pc: { ...this.state.pc, ...pc }, trouble: '' }) } catch (error) { this.setState({ trouble: error.message }) }
    this.setState({ busy: false })
  }
  /** Trycken går i den ordning de gjordes. */
  give(body) { const { bot } = this.state.pc; this.line = this.line.then(() => post(`dator/${bot}/in`, body)).catch(error => { this.setState({ trouble: error.message }) }); return this.line }
  tap = event => {
    const { pc } = this.state
    if (pc?.state !== 'du') return
    const box = event.currentTarget.getBoundingClientRect(), x = (event.clientX - box.left) / box.width, y = (event.clientY - box.top) / box.height
    const hit = (pc.fields ?? []).find(f => x >= f.x - .01 && x <= f.x + f.w + .01 && y >= f.y - .006 && y <= f.y + f.h + .006), el = this.field
    // Tangentbordet får bara komma fram i samma ögonblick som trycket, så fältet måste vara känt redan nu.
    if (hit) { Object.assign(el, { type: hit.secret ? 'password' : 'text', inputMode: hit.keys, autocomplete: hit.fill, value: MARK }); el.focus({ preventScroll: true }) } else el.blur()
    this.setState({ spot: { x: x * 100, y: y * 100, n: Date.now() } })
    call('kann', { kind: 'val' })
    this.give({ type: 'tryck', x, y })
  }
  typed = event => {
    const { value } = event.target
    event.target.value = MARK
    if (!value) return this.give({ type: 'knapp', key: 'Backspace' })
    const text = value.replaceAll(MARK, '')
    if (text) this.give({ type: 'text', text })
  }
  // Bilden är högre än fönstret och rullar i det. Vid kanten rullar sidan på datorn vidare.
  touch = event => { this.from = { y: event.touches[0].clientY, top: this.pane.scrollTop, room: this.pane.scrollHeight - this.pane.clientHeight } }
  lift = async event => {
    if (this.state.pc?.state !== 'du' || !this.from) return
    const { y, top: before, room } = this.from, moved = y - event.changedTouches[0].clientY, down = moved > 40 && before >= room - 2, up = moved < -40 && before <= 2
    if (!down && !up) return
    const got = await this.give({ type: 'rulla', x: .5, y: .5, dy: down ? 420 : -420 }), pane = this.pane
    if (got?.moved && pane) setTimeout(() => { pane.scrollTop -= got.moved * pane.clientWidth / (this.state.pc.w ?? 390) }, 160)
  }
  render(_, { pc, picture, trouble, busy, spot }) {
    const at = pc?.state ?? 'ledig', bird = pc?.bot ? look(pc.bot) : look('hugin'), needs = at === 'behover', mine = at === 'du', other = pc?.others?.[0]
    const round = 'flex: none; height: 44px; padding: 0 18px; border: 0; border-radius: 22px; font-size: 16px; font-weight: 600'
    return html`<div class="skarm" style=${PAGE}>
<header style=${`display: flex; align-items: center; gap: 4px; padding: ${top(46)} 16px 0 8px`}><button aria-label="Tillbaka till flocken" onClick=${back} style="flex: none; width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Back} /></button><div style="flex: 1; min-width: 0"><h1 style="margin: 0; font-size: 18px; line-height: 1.2; font-weight: 600">Flockens dator</h1><p role="status" style="margin: 1px 0 0; font-size: 14px; line-height: 1.3; color: #A6A6A6">${pc ? STATUS[at](bird.name) : 'Ansluter'}</p></div>${needs && html`<button disabled=${busy} onClick=${() => this.act('ta')} style=${`${round}; background: #F4F4F4; color: #000`}>Ta över</button>`}${mine && html`<button disabled=${busy} onClick=${() => this.act('lamna')} style=${`${round}; background: #A9B8FF; color: #000`}>Lämna tillbaka</button>`}</header>
<main style="flex: 1; min-height: 0; overflow-y: auto; padding: 14px 16px 0">
<div style="padding-left: 10px"><${Fagel} shape=${bird.shape} tint=${bird.c} mood=${pc ? MOOD[at] : 'vila'} size=${96} /></div>
<section aria-label="Datorns skärm" style=${`position: relative; height: 318px; box-sizing: border-box; overflow: hidden; display: flex; flex-direction: column; background: #F4F4F4; color: #000; border-radius: 0 0 24px 24px; box-shadow: 0 0 0 3px ${mine ? '#A9B8FF' : 'transparent'}`}>
<p style="flex: none; margin: 0; padding: 12px 14px 0"><span style="display: block; padding: 8px 16px; background: #E2E2E2; border-radius: 18px; font-size: 14px; color: #3D3D3D; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${pc?.address || 'Ingen sida öppen'}</span></p>
${picture && pc?.bot ? html`<div class="ruta" ref=${el => { if (el) this.pane = el }} onTouchStart=${this.touch} onTouchEnd=${this.lift} style="flex: 1; min-height: 0; margin-top: 10px; overflow-y: auto"><div onClick=${this.tap} style="position: relative"><img alt=${pc.title || 'Sidan på datorn'} src=${picture} draggable="false" style=${`display: block; width: 100%; aspect-ratio: ${pc.w} / ${pc.h}`} />${spot && mine && html`<span key=${spot.n} class="tryck" style=${`left: ${spot.x}%; top: ${spot.y}%`}></span>`}</div></div>`
  : html`<div style="padding: 24px 24px 0"><h2 style="margin: 0; font-size: 24px; line-height: 1.2; font-weight: 600">${pc?.bot || !pc ? 'Ett ögonblick' : 'Datorn är ledig'}</h2><p style="margin: 6px 0 0; font-size: 16px; line-height: 1.4; color: #3D3D3D">${pc?.bot || !pc ? 'Bilden är på väg.' : 'Be en bot att göra något på en webbsida, så syns det här. Du kan ta över när den behöver dig.'}</p></div>`}
<input class="skriv" aria-label="Skriv på datorn" tabindex="-1" autocorrect="off" autocapitalize="off" spellcheck="false" enterkeyhint="go" ref=${el => { this.field = el }} onInput=${this.typed} onKeyDown=${e => { if (e.key === 'Enter') { e.preventDefault(); this.give({ type: 'knapp', key: 'Enter' }) } }} />
</section>
${pc?.task && html`<h2 style="margin: 22px 0 12px; font-size: 17px; font-weight: 600">${bird.name} ${pc.task}</h2>`}
${pc?.steps?.length > 0 && html`<${Steps} steps=${pc.steps.slice(-6)} run=${at !== 'klar'} />`}
</main>
${trouble && html`<p role="alert" style="margin: 0 16px 10px; font-size: 14px; line-height: 1.35; color: #A6A6A6; text-align: center">${trouble}</p>`}
${other && html`<button onClick=${() => { this.bot = other.bot; this.seen = 0; this.nr = 0; this.setState({ pc: null, picture: '' }) }} style="display: flex; align-items: center; gap: 12px; margin: 0 16px 22px; padding: 12px 0 0; background: none; border: 0; border-top: 1px solid #2B2B2B; font-size: 15px; color: #A6A6A6; text-align: left"><${Fagel} shape=${look(other.bot).shape} tint=${look(other.bot).c} mood=${other.state === 'kor' ? 'jobbar' : 'fragar'} size=${44} /><span>${look(other.bot).name} ${other.task} i ett eget fönster</span></button>`}
</div>`
  }
}
