import { Component, html } from '../lib/preact.js'
import { call } from '../lib/brygga.js'
import { Edit, Fagel, Picture, Swap, Voice, hold, top } from '../lib/delar.js'
import { lift } from '../lib/rorelse.js'
import { botOf, dropChat, go, look, moodOf, newChat, openMain, s, trouble } from '../lib/lager.js'

const plain = 'background: none; border: 0; padding: 0; color: #F4F4F4; text-align: left'
const cut = 'overflow: hidden; text-overflow: ellipsis; white-space: nowrap'
const round = 'width: 46px; height: 46px; display: grid; place-items: center; background: #1F1F1F; border: 0; border-radius: 23px; padding: 0; color: #D0D0D0'

/** En plats på linan, med namnet under. */
const Seat = ({ name, bright, tap, children }) => html`<button onClick=${tap} style=${`${plain}; flex: none; min-width: 74px; display: flex; flex-direction: column`}>
<span aria-hidden="true" style="height: 60px; display: flex; align-items: flex-end; justify-content: center; border-bottom: 2px solid #F4F4F4">${children}</span>
<span style=${`max-width: 108px; box-sizing: border-box; padding: 8px 5px 0; font-size: 13px; text-align: center; color: ${bright ? '#F4F4F4' : '#A6A6A6'}; ${cut}`}>${name}</span></button>`

/** Hugin överst, bottarna på rad på linan och chattarna under. */
export class Menu extends Component {
  state = { going: null }
  // Medan menyn är undanskjuten ritas den inte om.
  shouldComponentUpdate(next) { return next.live || this.props.live }
  // Raden fälls ihop innan den är borta.
  drop = async c => { if (await call('meny', { title: c.title, items: [{ text: 'Ta bort chatten', danger: true }] }) !== 0) return; this.setState({ going: c.id }); setTimeout(() => dropChat(c.id).catch(trouble).then(() => this.setState({ going: null })), 230) }
  render({ close, left }, { going }) {
  const { bots, groups, chats, waiting } = s.flock, to = (name, more) => e => { go(name, { ...more, ...(name === 'bot' && !groups.some(g => g.id === more.chat) && lift(e.currentTarget) && { lands: true }) }); left() }
  const needs = r => r.cards > 0 || r.state === 'väntar' || r.state === 'behöver'
  return html`<div style="position: absolute; inset: 0; background: #0E0E0E">
<div class="rulla" style=${`position: absolute; inset: 0; touch-action: pan-y; overflow-y: auto; padding: ${top(50)} 0 104px`}>
<button onClick=${to('bot', { chat: 'hugin' })} style=${`${plain}; width: 100%; display: flex; align-items: center; gap: 14px; padding: 6px 20px`}><${Fagel} shape="korp" tint=${look('hugin').c} mood=${moodOf('hugin')} size=${50} />
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 20px; font-weight: 600; letter-spacing: -0.015em">Hugin</span><span style=${`font-size: 15px; color: #9A9A9A; ${cut}`}>${botOf('hugin')?.role || 'Din personliga assistent'}</span></span></button>
<div style="display: flex; align-items: center; justify-content: space-between; margin: 14px 20px 0"><button onClick=${to('flock')} style=${`${plain}; min-height: 44px; display: flex; align-items: center; gap: 7px; font-size: 15px; color: #9A9A9A`}>Bottar<svg aria-hidden="true" width="7" height="12" viewBox="0 0 10 18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button>${waiting.length > 0 && html`<span style="font-size: 14px"><${Swap} text=${`${waiting.length} väntar på dig`} /></span>`}</div>
<div class="rulla" style="overflow-x: auto"><div style="width: max-content; min-width: 100%; box-sizing: border-box; display: flex; padding: 2px 12px 0">
${groups.map(g => html`<${Seat} key=${g.id} name=${g.name} bright=${needs(g)} tap=${to('bot', { chat: g.id })}>${g.members.slice(0, 3).map((id, i) => html`<span key=${id} style=${i ? 'margin-left: -4px' : ''}><${Fagel} shape=${look(id).shape} tint=${look(id).c} mood="vila" size=${25} /></span>`)}<//>`)}
${bots.filter(b => b.id !== 'hugin').map(b => html`<${Seat} key=${b.id} name=${b.name} bright=${needs(b)} tap=${to('bot', { chat: b.id })}><${Fagel} shape=${b.figure} tint=${b.color} mood=${moodOf(b.id)} size=${54} /><//>`)}
<${Seat} name="Ny bot" tap=${to('nybot')}><span style="width: 38px; height: 38px; margin-bottom: 9px; display: grid; place-items: center; background: #1F1F1F; border-radius: 19px; color: #D0D0D0"><svg width="16" height="16" viewBox="0 0 20 20" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></span><//>
<span aria-hidden="true" style="flex: 1; height: 60px; border-bottom: 2px solid #F4F4F4"></span>
</div></div>
<main aria-label="Tidigare chattar" style="display: flex; flex-direction: column; padding: 22px 20px 0">
${chats.map(c => html`<button key=${c.id} class=${going === c.id ? 'bort' : ''} aria-current=${c.id === s.chat ? 'true' : undefined} ...${hold(() => this.drop(c))} onClick=${e => { if (e.currentTarget.held) return; close(); openMain(c.id) }} style=${`${plain}; flex: none; min-height: 50px; margin: 0 -12px; padding: 0 12px; border-radius: 16px; background: ${c.id === s.chat ? '#1C1C1C' : 'transparent'}; font-size: 17px; ${cut}`}>${c.title}</button>`)}
</main>
</div>
<div style="position: absolute; left: 0; right: 0; bottom: 0; display: flex; align-items: center; gap: 10px; padding: 34px 16px 26px; background: linear-gradient(rgba(14,14,14,0), #0E0E0E 42%); pointer-events: none">
<button aria-label="Röstläge" onClick=${to('rost')} style=${round + '; pointer-events: auto'}><${Voice} s=${20} /></button>
<button aria-label="Bilder" onClick=${to('bild')} style=${round + '; pointer-events: auto'}><${Picture} s=${20} /></button>
<span style="flex: 1"></span>
<button onClick=${() => { close(); newChat() }} style="pointer-events: auto; height: 46px; display: flex; align-items: center; gap: 9px; padding: 0 20px 0 17px; background: #F4F4F4; color: #000; border: 0; border-radius: 23px; font-size: 17px; font-weight: 600"><${Edit} />Chatt</button>
</div>
</div>`
  }
}
