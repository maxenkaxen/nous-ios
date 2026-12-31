import { Component, html } from '../lib/preact.js'
import { call, get, tap } from '../lib/brygga.js'
import { Edit, Fagel, Swap, Voice, hold, top } from '../lib/delar.js'
import { lift } from '../lib/rorelse.js'
import { botOf, dropChat, go, look, moodOf, newChat, openMain, s, trouble } from '../lib/lager.js'
import { Marked, find, words } from '../lib/sok.js'
import { age, brief } from '../lib/tid.js'

const plain = 'background: none; border: 0; padding: 0; color: #F4F4F4; text-align: left'
const cut = 'overflow: hidden; text-overflow: ellipsis; white-space: nowrap'
const round = 'flex: none; width: 46px; height: 46px; display: grid; place-items: center; background: #1F1F1F; border: 0; border-radius: 23px; padding: 0; color: #D0D0D0'

/** En plats på linan, med namnet under. */
const Seat = ({ name, bright, tap, children }) => html`<button onClick=${tap} style=${`${plain}; flex: none; min-width: 74px; display: flex; flex-direction: column`}>
<span aria-hidden="true" style="height: 60px; display: flex; align-items: flex-end; justify-content: center; border-bottom: 2px solid #F4F4F4">${children}</span>
<span style=${`max-width: 108px; box-sizing: border-box; padding: 8px 5px 0; font-size: 13px; text-align: center; color: ${bright ? '#F4F4F4' : '#A6A6A6'}; ${cut}`}>${name}</span></button>`

/** En träff i sökningen: var den finns, när det sades och vad som stod. */
const Hit = ({ h, need, open }) => html`<button class="traff" onClick=${open}>
${(h.bot || h.group) && html`<${Fagel} shape=${look(h.group ? h.group.members[0] : h.id).shape} tint=${look(h.group ? h.group.members[0] : h.id).c} mood="vila" size=${38} />`}
<span><span><span style=${cut}><${Marked} text=${h.title} need=${need} /></span>${h.at > 0 && html`<span>${brief(h.at)}</span>`}</span>${h.text && html`<span><${Marked} text=${h.text} need=${need} /></span>`}</span></button>`

/** Hugin överst, bottarna på rad på linan och chattarna under. Sökningen får hela skärmen. */
export class Menu extends Component {
  state = { going: null, seek: false, q: '', far: [], alone: false }
  // Medan menyn är undanskjuten ritas den inte om.
  shouldComponentUpdate(next, state) { return next.live || this.props.live || state !== this.state }
  componentDidUpdate(before) { if (before.live && !this.props.live && this.state.seek) this.reset() }
  componentWillUnmount() { clearTimeout(this.timer) }
  // Raden fälls ihop innan den är borta.
  drop = async c => { if (await call('meny', { title: c.title, items: [{ text: 'Ta bort chatten', danger: true }] }) !== 0) return; this.setState({ going: c.id }); setTimeout(() => dropChat(c.id).catch(trouble).then(() => this.setState({ going: null })), 230) }

  // Fältet finns redan i knappen, för telefonen visar bara tangentbordet om det får fokus i själva trycket.
  seek = () => { tap('val'); this.input.focus(); this.setState({ seek: true }); this.props.widen(true); this.list.scrollTo({ top: 0 }) }
  reset() { clearTimeout(this.timer); this.setState({ seek: false, q: '', far: [], alone: false }) }
  quit = () => { tap('val'); this.input.blur(); this.reset(); this.props.widen(false) }
  type = q => {
    const need = words(q)
    // Skriver man vidare på samma ord gäller de träffar som fortfarande stämmer.
    this.setState(({ far }) => ({ q, far: far.filter(h => need.length && need.every(w => h.snippet.toLocaleLowerCase('sv').includes(w))) }))
    clearTimeout(this.timer)
    if (q.trim().length < 2) return
    this.timer = setTimeout(() => get('sok?q=' + encodeURIComponent(q.trim())).then(far => { if (this.state.q === q) this.setState({ far, alone: false }) }, () => { if (this.state.q === q) this.setState({ alone: true }) }), 140)
  }
  pull = e => { if (this.state.seek && Math.abs(e.touches[0].clientY - this.from) > 12) document.activeElement?.blur() }

  render({ close, left }, { going, seek, q, alone, far }) {
    const { bots, groups, chats, waiting } = s.flock, to = (name, more) => e => { go(name, { ...more, ...(name === 'bot' && !groups.some(g => g.id === more.chat) && lift(e.currentTarget) && { lands: true }) }); left() }
    const needs = r => r.cards > 0 || r.state === 'väntar' || r.state === 'behöver', need = words(q), hits = need.length ? find(need, s.flock, s.threads, far) : null
    const show = h => e => { document.activeElement?.blur(); s.find = h.message ? { chat: h.id, id: h.message } : null; if (h.bot || h.group) to('bot', { chat: h.id })(e); else { close(); openMain(h.id) } }
    let last = ''
    return html`<div style="position: absolute; inset: 0; background: #0E0E0E; overflow: hidden">
<div class="rulla" ref=${el => { if (el) this.list = el }} onTouchStart=${e => { this.from = e.touches[0].clientY }} onTouchMove=${this.pull} style=${`position: absolute; inset: 0; touch-action: pan-y; overflow-y: auto; padding: ${top(50)} 0 calc(104px + var(--tb, 0px))`}>
<div class=${'veck' + (seek ? '' : ' uppe')} inert=${seek}><div>
<button onClick=${to('bot', { chat: 'hugin' })} style=${`${plain}; width: 100%; display: flex; align-items: center; gap: 14px; padding: 6px 20px`}><${Fagel} shape="korp" tint=${look('hugin').c} mood=${moodOf('hugin')} size=${50} />
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 20px; font-weight: 600; letter-spacing: -0.015em">Hugin</span><span style=${`font-size: 15px; color: #9A9A9A; ${cut}`}>${botOf('hugin')?.role || 'Din personliga assistent'}</span></span></button>
<div style="display: flex; align-items: center; justify-content: space-between; margin: 14px 20px 0"><button onClick=${to('flock')} style=${`${plain}; min-height: 44px; display: flex; align-items: center; gap: 7px; font-size: 15px; color: #9A9A9A`}>Bottar<svg aria-hidden="true" width="7" height="12" viewBox="0 0 10 18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button>${waiting.length > 0 && html`<span style="font-size: 14px"><${Swap} text=${`${waiting.length} väntar på dig`} /></span>`}</div>
<div class="rulla" style="overflow-x: auto"><div style="width: max-content; min-width: 100%; box-sizing: border-box; display: flex; padding: 2px 12px 0">
${groups.map(g => html`<${Seat} key=${g.id} name=${g.name} bright=${needs(g)} tap=${to('bot', { chat: g.id })}>${g.members.slice(0, 3).map((id, i) => html`<span key=${id} style=${i ? 'margin-left: -4px' : ''}><${Fagel} shape=${look(id).shape} tint=${look(id).c} mood="vila" size=${25} /></span>`)}<//>`)}
${bots.filter(b => b.id !== 'hugin').map(b => html`<${Seat} key=${b.id} name=${b.name} bright=${needs(b)} tap=${to('bot', { chat: b.id })}><${Fagel} shape=${b.figure} tint=${b.color} mood=${moodOf(b.id)} size=${54} /><//>`)}
<${Seat} name="Ny bot" tap=${to('nybot')}><span style="width: 38px; height: 38px; margin-bottom: 9px; display: grid; place-items: center; background: #1F1F1F; border-radius: 19px; color: #D0D0D0"><svg width="16" height="16" viewBox="0 0 20 20" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></span><//>
<span aria-hidden="true" style="flex: 1; height: 60px; border-bottom: 2px solid #F4F4F4"></span>
</div></div></div></div>
<main aria-label=${hits ? 'Träffar' : 'Tidigare chattar'} style="display: flex; flex-direction: column; padding: 8px 20px 0">
${hits ? hits.map(h => html`<${Hit} key=${h.id} h=${h} need=${need} open=${show(h)} />`) : chats.map(c => {
    const label = age(c.updated), first = label !== last
    last = label
    return html`${first && html`<h2 key=${label} class="nar">${label}</h2>`}<button key=${c.id} class=${going === c.id ? 'bort' : ''} aria-current=${c.id === s.chat ? 'true' : undefined} ...${hold(() => this.drop(c))} onClick=${e => { if (e.currentTarget.held) return; close(); openMain(c.id) }} style=${`${plain}; flex: none; min-height: 50px; margin: 0 -12px; padding: 0 12px; border-radius: 16px; background: ${c.id === s.chat ? '#1C1C1C' : 'transparent'}; font-size: 17px; ${cut}`}>${c.title}</button>`
  })}
${hits && !hits.length && html`<p role="status" class="ny" style="margin: 14px 0 0; font-size: 17px; line-height: 1.4; color: #A6A6A6">Inget om ${q.trim()}.</p>`}
${hits && alone && html`<p role="status" class="ny" style="margin: 14px 0 0; font-size: 14px; line-height: 1.4; color: #9A9A9A">Jag når inte servern, så jag söker bara i det som är sparat i telefonen.</p>`}
</main>
</div>
<div class=${'menybas' + (seek ? ' soker' : '')}>
<button aria-label="Röstläge" inert=${seek} onClick=${to('rost')} style=${round}><${Voice} s=${20} /></button>
<form class="sokfalt" role="search" onSubmit=${e => { e.preventDefault(); this.input.blur() }}>
<button type="button" aria-label="Sök" onClick=${this.seek} disabled=${seek}><svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="8.800" cy="8.8" r="5.400" /><path d="m13 13 4 4" /></svg></button>
<input aria-label="Sök i det ni har skrivit" placeholder="Sök i det ni har skrivit" value=${q} tabindex=${seek ? 0 : -1} aria-hidden=${!seek} maxlength="80" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" enterkeyhint="search" ref=${el => { if (el) this.input = el }} onInput=${e => this.type(e.target.value)} />
<button type="button" aria-label="Sluta söka" inert=${!seek} onClick=${this.quit}><svg aria-hidden="true" width="16" height="16" viewBox="0 0 16 16" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="m3 3 10 10M13 3 3 13" /></svg></button>
</form>
<span style="flex: 1"></span>
<button inert=${seek} onClick=${() => { close(); newChat() }} style="flex: none; height: 46px; display: flex; align-items: center; gap: 9px; padding: 0 20px 0 17px; background: #F4F4F4; color: #000; border: 0; border-radius: 23px; font-size: 17px; font-weight: 600"><${Edit} />Chatt</button>
</div>
</div>`
  }
}
