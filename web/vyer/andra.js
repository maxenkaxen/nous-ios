// Ändra en bot som redan finns. Allt sparas direkt, så det finns ingen knapp att glömma.
import { Component, html } from '../lib/preact.js'
import { call, get, post, remove as erase, tap } from '../lib/brygga.js'
import { Back, Fagel, PAGE, Swap, top } from '../lib/delar.js'
import { NAMES, back, botOf, changed, dropBot, home, refresh, s } from '../lib/lager.js'
import { calm } from '../lib/rorelse.js'
import { Choice, Figures, Switch, Tints } from '../lib/val.js'

const DAYS = [['M', 'Måndag'], ['T', 'Tisdag'], ['O', 'Onsdag'], ['T', 'Torsdag'], ['F', 'Fredag'], ['L', 'Lördag'], ['S', 'Söndag']], MOST = 6
const OFTEN = ['Den gör bara det du ber om.', 'Den tar en egen runda ungefär en gång om dagen, och hör av sig om något är värt att veta.', 'Den tar flera egna rundor om dagen.']
const Head = ({ children, id }) => html`<h2 id=${id} style="flex: none; margin: 30px 0 10px; font-size: 17px; line-height: 1.3; font-weight: 600">${children}</h2>`
const Hint = ({ children }) => html`<p style="flex: none; margin: 10px 0 0; font-size: 14px; line-height: 1.4; color: #9A9A9A">${children}</p>`
const line = 'flex: none; box-sizing: border-box; width: 100%; padding: 0; background: none; border: 0; outline: 0; text-align: center; color: '

/** Instruktionen kan vara lång. Den visas hopfälld tills man trycker på den. */
class Job extends Component {
  open = false
  fit() {
    const el = this.el, pane = el?.closest('main'), at = pane?.scrollTop
    if (!el) return
    el.style.height = 'auto'
    const full = el.scrollHeight + 2, cut = !this.open && full > 236
    el.style.height = (cut ? 208 : full) + 'px'
    el.classList.toggle('hopfalld', cut)
    if (pane) pane.scrollTop = at
  }
  componentDidMount() { this.fit() }
  componentDidUpdate(before) { if (before.value !== this.props.value) this.fit() }
  render({ value, set, done, wait }) {
    return html`<textarea aria-labelledby="jobbet" rows="3" value=${value} disabled=${wait} placeholder=${wait ? 'Hämtar' : 'Skriv vad den ska göra'} maxlength="6000" ref=${el => { if (el) this.el = el }} onFocus=${() => { if (!this.open) { this.open = true; this.fit() } }} onBlur=${done} onInput=${e => set(e.target.value)} class="jobbet"></textarea>`
  }
}

export class Andra extends Component {
  state = { more: null, own: {}, note: '', fault: '' }
  patch = {}
  componentDidMount() {
    get('bottar/' + this.props.bot).then(more => this.setState({ more }, this.show), error => this.setState({ fault: error.message }))
  }
  /** Kommer man hit för minnenas skull visas de direkt. */
  show = () => { const el = this.props.to && document.getElementById(this.props.to), pane = el?.closest('main'); if (el) setTimeout(() => pane.scrollTo({ top: el.offsetTop - pane.offsetTop - 14, behavior: calm.matches ? 'instant' : 'smooth' }), 420) }
  componentWillUnmount() { this.gone = true; clearTimeout(this.timer); clearTimeout(this.calm); this.send() }

  /** Ändrar på skärmen direkt och på servern strax efter. Text får skrivas klart först. */
  set(change, ms = 0) {
    Object.assign(this.patch, change)
    this.setState(({ own }) => ({ own: { ...own, ...change }, fault: '' }))
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.send(), ms)
  }
  async send() {
    const { bot: id } = this.props, patch = this.patch
    // Ett tomt namn eller jobb är någon som skriver om det.
    for (const key of ['name', 'job', 'role']) if (key in patch && !patch[key].trim()) delete patch[key]
    this.patch = {}
    if (!Object.keys(patch).length) return
    if (this.sending) await this.sending
    if (!this.gone) this.setState({ note: 'Sparar' })
    this.sending = post('bottar/' + id, patch).then(now => {
      s.flock.bots = s.flock.bots.map(b => b.id === id ? { ...b, ...now } : b)
      changed()
      if (this.gone) return
      this.setState({ note: 'Sparat' })
      clearTimeout(this.calm); this.calm = setTimeout(() => this.setState({ note: '' }), 1800)
    }, error => {
      if (this.gone) { s.trouble = error.message; return changed() }
      // Det som inte gick att spara får inte se ut som om det gick.
      const { name, job, role, ...rest } = patch
      this.setState(({ own }) => ({ note: '', fault: error.message, own: Object.fromEntries(Object.entries(own).filter(([k]) => !(k in rest))) }))
    }).finally(() => { this.sending = null })
    return this.sending
  }
  flush = () => { clearTimeout(this.timer); this.send() }

  async drop(name) {
    if (await call('meny', { title: `${name} och allt ni har skrivit försvinner.`, items: [{ text: 'Ta bort ' + name, danger: true }] }) !== 0) return
    clearTimeout(this.timer); this.patch = {}
    dropBot(this.props.bot).then(() => home('flock'), error => this.setState({ fault: error.message }))
  }
  forget(id) {
    tap('val')
    const had = this.state.more.memory
    this.setState(({ more }) => ({ more: { ...more, memory: had.filter(m => m.id !== id) } }))
    erase('minnen/' + id).catch(error => this.setState(({ more }) => ({ more: { ...more, memory: had }, fault: error.message })))
  }

  render({ bot: id }, { more, own, note, fault }) {
    const known = botOf(id)
    if (!known && !more) return html`<div class="skarm" style=${PAGE}></div>`
    const now = { ...more, ...known, ...own }, boss = id === 'hugin', wait = !more && !('job' in own), days = now.on || 'days' in own ? now.days : null, times = now.times ?? [], drive = now.on ? now.drive : 0
    const enter = e => { if (e.key === 'Enter') e.currentTarget.blur() }
    const at = (time, i) => this.set({ days, times: [...new Set(i < 0 ? [...times, time] : times.map((t, n) => n === i ? time : t))].sort() }, 500)
    const extra = () => { tap('val'); const free = ['08.00', '12.00', '18.00', '21.00', '07.00', '10.00', '15.00'].find(t => !times.includes(t)); if (free) at(free, -1) }
    return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; background: #000; display: flex; align-items: center; justify-content: space-between; padding: ${top(40)} 12px 0`}><button aria-label="Tillbaka" onClick=${back} style="width: 72px; height: 44px; display: flex; align-items: center; padding: 0 11px; background: none; border: 0; color: #F4F4F4"><${Back} /></button><h1 style="margin: 0; font-size: 17px; font-weight: 600">Ändra</h1><span role="status" style="width: 72px; padding-right: 8px; box-sizing: border-box; font-size: 15px; color: #A6A6A6; text-align: right"><${Swap} text=${note} /></span></header>
<main onClick=${e => { if (!e.target.closest('button, input, textarea, label')) document.activeElement?.blur() }} style="flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column; padding: 0 20px calc(24px + var(--botten-kant, 24px))">
<div style="display: flex; flex: none; justify-content: center; padding-top: 6px; border-bottom: 2px solid #F4F4F4"><${Fagel} shape=${now.figure} tint=${now.color} mood=${note === 'Sparat' ? 'klar' : note ? 'lyssnar' : 'vila'} size=${148} /></div>
<input aria-label="Namn på boten" value=${now.name} maxlength="14" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="done" onKeyDown=${enter} onBlur=${this.flush} onInput=${e => this.set({ name: e.target.value }, 1200)} style=${line + '#F4F4F4; height: 52px; margin-top: 6px; font-size: 34px; font-weight: 500; letter-spacing: -0.02em'} />
<input aria-label="Vad den gör, i några ord" value=${now.role} maxlength="24" autocomplete="off" enterkeyhint="done" onKeyDown=${enter} onBlur=${this.flush} onInput=${e => this.set({ role: e.target.value }, 1200)} style=${line + '#A6A6A6; height: 32px; font-size: 17px'} />
${fault && html`<p role="alert" class="ny" style="flex: none; margin: 10px 0 0; font-size: 15px; line-height: 1.35; color: #FF7A66; text-align: center">${fault}</p>`}

<${Head} id="jobbet">Instruktioner<//>
<${Job} value=${now.job ?? ''} wait=${wait} set=${job => this.set({ job }, 1500)} done=${this.flush} />
<${Hint}>Du kan också skriva i chatten vad som ska bli annorlunda, så ändrar ${boss ? 'Hugin' : 'den'} sig.<//>

<${Head}>Egna initiativ<//>
<${Choice} label="Egna initiativ" items=${['Aldrig', 'Lagom', 'Ofta']} at=${drive} set=${n => this.set({ drive: n, ...(!now.on && { on: true, days: null }) })} />
<${Hint}>${OFTEN[drive]}<//>

<div style="flex: none; height: 18px"></div>
<${Switch} on=${!!days} set=${on => this.set(on ? { days: now.days ?? [1, 2, 3, 4, 5], times: now.times ?? ['08.00'], on: true } : { days: null, times: null })} sub="Gör sitt jobb på fasta tider">Rutin<//>
<div class=${'veck' + (days ? ' uppe' : '')} inert=${!days}><div style="min-height: 0; overflow: hidden">
<div role="group" aria-label="Dagar" style="display: flex; justify-content: space-between; padding: 6px 0 14px">${DAYS.map(([letter, name], i) => { const on = days?.includes(i + 1); return html`<button key=${name} aria-label=${name} aria-pressed=${!!on} class="dag" onClick=${() => { const next = on ? days.filter(d => d !== i + 1) : [...days, i + 1].sort(); if (next.length) { tap('val'); this.set({ days: next, times }, 400) } }}>${letter}</button>` })}</div>
<div role="group" aria-label="Tider" style="display: flex; flex-wrap: wrap; gap: 8px; padding-bottom: 6px">${times.map((time, i) => html`<span key=${i} class="tid popp"><input type="time" aria-label=${'Tid ' + (i + 1)} value=${time.replace('.', ':')} onChange=${e => { if (e.target.value) at(e.target.value.replace(':', '.'), i) }} />${times.length > 1 && html`<button aria-label=${'Ta bort ' + time} onClick=${() => { tap('val'); this.set({ days, times: times.filter(t => t !== time) }) }}><svg aria-hidden="true" width="12" height="12" viewBox="0 0 12 12" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M2 2l8 8M10 2l-8 8" /></svg></button>`}</span>`)}
${times.length < MOST && html`<button aria-label="Lägg till en tid" onClick=${extra} style="width: 46px; height: 46px; display: grid; place-items: center; padding: 0; background: none; border: 1px solid #3A3A3A; border-radius: 23px; color: #D0D0D0"><svg aria-hidden="true" width="16" height="16" viewBox="0 0 20 20" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></button>`}</div>
</div></div>

<${Switch} on=${now.careful} set=${careful => this.set({ careful })}>Fråga mig innan den skickar något<//>
<${Switch} on=${now.deep} set=${deep => this.set({ deep })} sub="Skickar ut flera hjälpare och läser många källor. Tar längre tid.">Extra noga<//>
${!boss && html`<${Switch} on=${now.mail} set=${mail => this.set({ mail })} sub="Den kan bara läsa. Du skickar alltid själv.">Får läsa min Gmail<//>`}

<${Head}>Utseende<//>
<${Figures} shape=${now.figure} color=${now.color} pick=${figure => this.set({ figure, ...(Object.values(NAMES).includes(now.name) && !boss && !s.flock.bots.some(b => b.name === NAMES[figure]) && { name: NAMES[figure] }) }, 300)} />
<div style="flex: none; height: 14px"></div>
<${Tints} color=${now.color} pick=${color => this.set({ color }, 300)} />

${more?.memory?.length > 0 && html`<${Head} id="minnen">Det den minns<//>
<ul style="flex: none; list-style: none; margin: 0; padding: 0">${more.memory.map(m => html`<li key=${m.id} style="display: flex; align-items: center; gap: 8px; min-height: 48px; border-top: 1px solid #262626"><span style="flex: 1; min-width: 0; padding: 10px 0; font-size: 16px; line-height: 1.4; color: #D8D8D8; overflow-wrap: anywhere">${m.text}</span><button aria-label=${'Glöm: ' + m.text} onClick=${() => this.forget(m.id)} style="flex: none; width: 44px; height: 44px; margin-right: -12px; display: grid; place-items: center; padding: 0; background: none; border: 0; color: #9A9A9A"><svg aria-hidden="true" width="14" height="14" viewBox="0 0 12 12" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"><path d="M2 2l8 8M10 2l-8 8" /></svg></button></li>`)}</ul>`}
${!boss && html`<button onClick=${() => this.drop(now.name)} style="flex: none; width: 100%; height: 54px; margin-top: 34px; background: #161616; border: 0; border-radius: 27px; color: #FF7A66; font-size: 17px; font-weight: 600">Ta bort ${now.name}</button>`}
</main>
</div>`
  }
}
