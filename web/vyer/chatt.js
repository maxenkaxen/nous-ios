import { Component, html, useRef, useState } from '../lib/preact.js'
import { call } from '../lib/brygga.js'
import { fjader } from '../lib/former.js'
import { Back, Fagel, Grow, Halt, Korp, PAGE, Steps, Up, hold, top } from '../lib/delar.js'
import { MODES, again, changed, dropChat, go, halt, keep, newChat, openMain, s, send, trouble, uuid } from '../lib/lager.js'
import { Text } from '../lib/text.js'
import { Scroll } from '../lib/rulla.js'

const FEATHER = fjader(390, 500)
export const ASK = ['Varför är himlen svart på natten?', 'Skriv ett rakt nej till ett möte', 'Hur länge ska ägget koka?']

/** Frågar i chatten som är öppen, eller börjar en ny. */
export function ask(text, more = {}) { if (!s.chat) { s.chat = uuid(); s.drafts[s.chat] = ''; s.drafts.ny = ''; s.bags.ny = [] } send(s.chat, text, more) }

const Photo = ({ id, data }) => html`<img src=${data ? 'data:image/jpeg;base64,' + data : 'bild/' + id} alt="Din bild" style="display: block; width: 100%; max-height: 300px; object-fit: cover; border-radius: 14px" />`
export const Sent = ({ m }) => html`${m.photos?.map(id => html`<${Photo} id=${id} data=${m.shown?.[id]} />`)}${m.files?.map(f => html`<span style="display: block; font-size: 15px; color: #A6A6A6">${f}</span>`)}${m.text.trim()}`
export const Failed = ({ m, chat }) => m.failed ? html`<button onClick=${() => again(chat, m.id)} style="align-self: flex-end; max-width: 86%; min-height: 44px; margin: -10px 0 0; padding: 0; background: none; border: 0; color: #A6A6A6; font-size: 14px; line-height: 1.35; text-align: right">${m.failed} Tryck för att försöka igen.</button>` : null

const round = 'width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: inherit; padding: 0'
class Answer extends Component {
  shouldComponentUpdate(next) { return next.m !== this.props.m || next.last !== this.props.last || next.copied !== this.props.copied }
  render({ m, chat, last, redo }) {
    return html`<div style="display: flex; flex-direction: column; gap: 12px">
      ${m.steps && html`<${Steps} steps=${m.steps} />`}
      ${m.text && html`<div style="font-size: 17px; line-height: 1.5; color: #ECECEC"><${Text} text=${m.text} /></div>`}
      ${(m.fault || m.stopped) && html`<p style="margin: 0; font-size: 16px; line-height: 1.45; color: #A6A6A6">${m.fault ?? 'Du avbröt svaret.'}</p>`}
      ${m.sources && html`<div style="display: flex; flex-direction: column; gap: 2px">${m.sources.map(({ title, url }) => html`<a href=${url} onClick=${e => { e.preventDefault(); call('oppna', { url }) }} style="min-height: 32px; display: flex; align-items: center; font-size: 15px; color: #A9B8FF; text-decoration: none"><span style="overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${title}</span></a>`)}</div>`}
      <div style="display: flex; align-items: center; margin-left: -12px; color: #9A9A9A">
        <${Copy} text=${m.text} />
        <button aria-label="Läs upp svaret" onClick=${() => go('rost', { chat, say: m.text })} style=${round}><svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 8v4h3l4 3.5v-11L6 8H3ZM13.500 7.5a3.500 3.5 0 0 1 0 5M15.800 5a7 7 0 0 1 0 10" /></svg></button>
        ${last && html`<button aria-label="Svara om" onClick=${redo} style=${round}><svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M16.500 10a6.500 6.5 0 1 1-2-4.7L16.500 7M16.500 3v4h-4" /></svg></button>`}
      </div>
    </div>`
  }
}
function Copy({ text }) {
  const [done, set] = useState(false)
  return html`<button aria-label=${done ? 'Kopierat' : 'Kopiera svaret'} onClick=${() => { call('kopiera', { text }); call('kann', { kind: 'latt' }); set(true); setTimeout(() => set(false), 1400) }} style=${round}>${done
    ? html`<svg class="ikon" aria-hidden="true" width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path class="a-once l18" d="m5 12.5 4.5 4.5L19 7.5" /></svg>`
    : html`<svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><rect x="7" y="7" width="10" height="10" rx="2.5" /><path d="M13 4.5A1.500 1.5 0 0 0 11.5 3h-7A1.500 1.5 0 0 0 3 4.5v7A1.500 1.5 0 0 0 4.500 13" /></svg>`}</button>`
}

export function Chat() {
  const [sheet, setSheet] = useState(false), [menu, setMenu] = useState(false), field = useRef()
  const chat = s.chat, key = chat ?? 'ny', thread = chat ? s.threads[chat] ?? [] : [], run = chat && s.runs[chat]
  const draft = s.drafts[key] ?? '', bag = s.bags[key] ?? [], filled = !!draft.trim() || bag.length > 0
  const steps = run?.steps.map((x, i, all) => [x.k, i === all.length - 1 ? x.t : x.klar]).slice(-4) ?? []
  const question = thread.findLast(m => m.role === 'du'), answers = thread.filter(m => m.role === 'nous')
  const submit = () => { if (filled) ask(draft.trim(), { photos: bag.filter(b => b.kind === 'bild').map(({ id, data }) => ({ id, data })), files: bag.filter(b => b.kind === 'fil').map(({ name, text }) => ({ name, text })) }) }
  const attach = async () => { const more = await call('bifoga'); if (more?.length) { s.bags[key] = [...bag, ...more.map(m => ({ id: uuid(), ...m }))].slice(0, 6); changed(); field.current?.focus() } }
  return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; display: flex; align-items: center; justify-content: space-between; padding: ${top(44)} 12px 8px`}>
<button aria-label="Öppna menyn" onClick=${() => { document.activeElement?.blur(); setMenu(true) }} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; border-radius: 22px; padding: 0"><svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M3 7.5h16M3 14.5h10" /></svg></button>
<button onClick=${() => { document.activeElement?.blur(); setSheet(true) }} style="height: 44px; display: flex; align-items: center; gap: 6px; padding: 0 14px; background: none; border: 0; color: #F4F4F4; font-size: 17px; font-weight: 600; border-radius: 22px">${MODES[s.mode][0]}<svg aria-hidden="true" width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="#9A9A9A" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M2.500 4.5 6 8l3.500-3.5" /></svg></button>
<button aria-label="Ny chatt" onClick=${newChat} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; border-radius: 22px; padding: 0"><svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M10 4H6a2.500 2.5 0 0 0-2.500 2.5V16A2.500 2.5 0 0 0 6 18.5h9.500A2.500 2.5 0 0 0 18 16v-4" /><path d="m9 13 .5-2.8L16.700 3a1.600 1.6 0 0 1 2.3 2.3l-7.200 7.2L9 13Z" /></svg></button>
</header>
${s.lost && html`<p role="status" style="margin: 0 20px 4px; font-size: 14px; line-height: 1.35; color: #A6A6A6; text-align: center">Jag når inte servern. Det du ser är sparat.</p>`}
${!thread.length && !run ? html`
<main style="flex: 1; min-height: 0; display: flex; flex-direction: column; justify-content: flex-end; padding: 0 20px 16px" onClick=${() => document.activeElement?.blur()}>
<svg class=${bag.length ? '' : 'goms'} hidden=${bag.length > 0} aria-hidden="true" width="390" height="500" viewBox="0 0 390 500" style=${`position: absolute; left: 50%; margin-left: -195px; top: ${top(40)}; pointer-events: none`}><g transform="rotate(28 195 250)" fill="none" stroke-linecap="round"><path d=${FEATHER.d} stroke="#8A8A8A" stroke-width="1" /><path d=${FEATHER.r} stroke="#F4F4F4" stroke-width="2" /></g></svg>
<h1 style="position: relative; margin: 0 0 14px; font-size: 42px; line-height: 1.05; font-weight: 500; letter-spacing: -0.025em">Vad undrar du?</h1>
<div style="position: relative; display: flex; flex-direction: column">
${ASK.map(q => html`<button key=${q} onClick=${() => ask(q)} style="min-height: 48px; display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 0; background: none; border: 0; border-top: 1px solid #262626; color: #D0D0D0; font-size: 16px; text-align: left">${q}<svg aria-hidden="true" width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="#8A8A8A" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" style="flex: none"><path d="M11 11V3H3M11 3 3 11" /></svg></button>`)}
</div>
</main>` : html`
<${Scroll} id=${chat} mark=${thread.length + (run ? run.text.length + 1 : 0)} style="gap: 22px; padding: 12px 20px 20px">
${thread.map(m => m.role === 'du' ? html`<div key=${m.id} style="align-self: flex-end; max-width: 82.86%; display: flex; flex-direction: column; gap: 14px"><p class="text" style="align-self: flex-end; max-width: 100%; box-sizing: border-box; margin: 0; padding: 11px 16px; background: #1F1F1F; border-radius: 22px 22px 6px 22px; font-size: 17px; line-height: 1.4; white-space: pre-wrap; display: flex; flex-direction: column; gap: 8px"><${Sent} m=${m} /></p><${Failed} m=${m} chat=${chat} /></div>`
  : m.role === 'nous' ? html`<${Answer} key=${m.id} m=${m} chat=${chat} last=${!run && m === answers.at(-1) && question} redo=${() => again(chat, question.id)} />` : null)}
${run && (run.text ? html`<div key="svar" style="display: flex; flex-direction: column; gap: 12px">${steps.length > 0 && html`<${Steps} steps=${steps.map(([k, t], i) => [k, i === steps.length - 1 ? run.steps.at(-1).klar : t])} />`}<div style="font-size: 17px; line-height: 1.5; color: #ECECEC"><${Text} text=${run.text} /></div></div>`
  : html`<div key="tanker" style="display: flex; flex-direction: column; gap: 14px"><div role="status" style="display: flex; align-items: center; gap: 12px; font-size: 16px; color: #A9B8FF"><${Fagel} shape="korp" tint="#F4F4F4" mood="skriver" size=${48} />${MODES[s.mode][2]}</div>${steps.length > 0 && html`<${Steps} steps=${steps} run />`}</div>`)}
<//>`}
<form class="falt" onSubmit=${e => { e.preventDefault(); submit() }} style="position: relative; margin: 0 10px 22px; padding: 6px 8px 8px; background: #161616; border: 1px solid #2B2B2B; border-radius: 28px">
${bag.length > 0 && html`<div style="display: flex; flex-wrap: wrap; gap: 8px; padding: 6px 6px 4px">${bag.map(b => html`<button type="button" key=${b.id} aria-label=${'Ta bort ' + (b.name ?? 'bilden')} onClick=${() => { s.bags[key] = bag.filter(x => x !== b); changed() }} style="height: 56px; display: flex; align-items: center; padding: 0; background: #262626; border: 0; border-radius: 14px; overflow: hidden; color: #F4F4F4; font-size: 15px">${b.kind === 'bild' ? html`<img alt="" src=${'data:image/jpeg;base64,' + b.data} style="display: block; width: 56px; height: 56px; object-fit: cover" />` : html`<span style="padding: 0 14px; max-width: 180px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${b.name}</span>`}</button>`)}</div>`}
<${Grow} label="Fråga Hugin" value=${draft} high=${46} focus=${field} input=${v => { s.drafts[key] = v; changed() }} submit=${submit} style="display: block; width: 100%; padding: 12px" />
<div style="display: flex; align-items: center; gap: 6px">
<button type="button" aria-label="Bifoga fil" onClick=${attach} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #D0D0D0; border-radius: 22px; padding: 0"><svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></button>
<button type="button" onClick=${() => go('bild')} style="height: 44px; display: flex; align-items: center; gap: 8px; padding: 0 12px; background: none; border: 0; color: #D0D0D0; font-size: 15px"><svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><rect x="3" y="3" width="14" height="14" rx="3.5" /><path d="m3.500 14 4-4 3.500 3.5 2-2 3.500 3.5" /><circle cx="12.8" cy="7.3" r="1.2" /></svg>Skapa bild</button>
<span style="flex: 1"></span>
${filled ? html`<button type="submit" aria-label="Skicka" style="width: 44px; height: 44px; display: grid; place-items: center; background: #F4F4F4; color: #000; border: 0; border-radius: 22px; padding: 0"><${Up} /></button>`
: run ? html`<button type="button" aria-label="Avbryt svaret" onClick=${() => halt(chat)} style="width: 44px; height: 44px; display: grid; place-items: center; background: #333333; color: #F4F4F4; border: 0; border-radius: 22px; padding: 0"><${Halt} /></button>`
: html`<button type="button" onClick=${() => go('rost', { chat })} style="height: 44px; display: flex; align-items: center; gap: 8px; padding: 0 18px 0 15px; background: #F4F4F4; color: #000; border: 0; border-radius: 22px; font-size: 16px; font-weight: 600"><svg aria-hidden="true" width="18" height="18" viewBox="0 0 18 18" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M2 7v4M6.500 3.5v11M11.500 5.5v7M16 7.5v3" /></svg>Prata</button>`}
</div>
</form>
${sheet && html`<div class="duk" style="position: absolute; inset: 0; z-index: 5; display: flex; flex-direction: column; justify-content: flex-end; background: rgba(0,0,0,.72)">
<button aria-label="Stäng" onClick=${() => setSheet(false)} style="flex: 1; background: none; border: 0"></button>
<section aria-label="Välj läge" style="padding: 22px 12px 30px; background: #161616; border-radius: 28px 28px 0 0">
<h2 style="margin: 0 12px 10px; font-size: 22px; font-weight: 500; letter-spacing: -0.015em">Hur ska jag svara?</h2>
${MODES.map(([name, about], i) => html`<button key=${name} aria-pressed=${i === s.mode} onClick=${() => { s.mode = i; setSheet(false); call('kann', { kind: 'val' }); keep(); changed() }} style="width: 100%; min-height: 68px; display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 10px 12px; background: none; border: 0; color: #F4F4F4; text-align: left"><span style="display: flex; flex-direction: column; gap: 3px"><span style="font-size: 17px; font-weight: 600">${name}</span><span style="font-size: 15px; color: #A6A6A6">${about}</span></span>${i === s.mode && html`<svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="#A9B8FF" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" style="flex: none"><path d="m4 10.5 4 4 8-9" /></svg>`}</button>`)}
</section>
</div>`}
${menu && html`<${Menu} close=${() => setMenu(false)} />`}
</div>`
}

const link = 'min-height: 46px; display: flex; align-items: center; flex: none; padding: 0; background: none; border: 0; color: inherit; font-size: 18px; text-align: left'
function Menu({ close }) {
  const to = name => () => { close(); go(name) }
  const drop = async c => { if (await call('meny', { title: c.title, items: [{ text: 'Ta bort chatten', danger: true }] }) === 0) dropChat(c.id).catch(trouble) }
  return html`<div class="duk" style="position: absolute; inset: 0; z-index: 5; display: flex; background: rgba(0,0,0,.72)">
<nav aria-label="Meny" style=${`width: 314px; box-sizing: border-box; display: flex; flex-direction: column; padding: ${top(52)} 20px 26px; background: #0E0E0E; border-right: 1px solid #262626`}>
<div style="display: flex; align-items: center; gap: 10px; margin-bottom: 20px; font-size: 22px; font-weight: 600; letter-spacing: -0.02em"><${Korp} />Hugin</div>
<button onClick=${to('rost')} style=${link}>Röstläge</button>
<button onClick=${to('bild')} style=${link}>Bilder</button>
<button onClick=${to('flock')} style=${link}>Bottar</button>
<button onClick=${to('nybot')} style=${link}>Ny bot</button>
<h2 style="margin: 26px 0 6px; font-size: 15px; font-weight: 500; color: #9A9A9A">Tidigare chattar</h2>
<main style="flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column">
${s.flock.chats.map(c => html`<button key=${c.id} ...${hold(() => drop(c))} onClick=${e => { if (e.currentTarget.held) return; close(); openMain(c.id) }} style="min-height: 46px; flex: none; padding: 0; background: none; border: 0; color: #D0D0D0; font-size: 16px; text-align: left; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${c.title}</button>`)}
</main>
</nav>
<button aria-label="Stäng menyn" onClick=${close} style="flex: 1; background: none; border: 0"></button>
</div>`
}
