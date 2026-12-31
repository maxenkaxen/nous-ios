import { Component, html, useEffect, useRef, useState } from '../lib/preact.js'
import { call, remove as erase, tap } from '../lib/brygga.js'
import { fjader } from '../lib/former.js'
import { Sky, newYear } from '../lib/nyar.js'
import { Art, art, picture } from '../lib/motiv.js'
import { Act, Dots, Edit, Grow, PAGE, Shown, Steps, Swap, hold, top } from '../lib/delar.js'
import { again, change, changed, forgot, go, halt, keep, look, modeNow, modes, newChat, openMain, s, send, uuid } from '../lib/lager.js'
import { Text, tidy } from '../lib/text.js'
import { Drawer, Sheet } from '../lib/lada.js'
import { Palette, lifted } from '../lib/reaktion.js'
import { Scroll } from '../lib/rulla.js'
import { Menu } from './meny.js'

const FEATHER = fjader(390, 500), WARM = ['#FFC65C', '#A9B8FF', '#FF9E8A']

/** Det som är på gång just nu: bottar som väntar på ett ja, det de har kommit med och chatten man nyss var i. Är inget på gång visas inget. */
function ahead() {
  const { waiting, bots, groups, chats } = s.flock, [last] = chats
  const rows = waiting.map(w => ({ id: w.id, chat: w.chat, text: w.title, by: look(w.bot).name + ' väntar', c: look(w.bot).c }))
  for (const b of [...bots, ...groups]) if (b.line && (b.unread || b.state === 'behöver') && !rows.some(r => r.chat === b.id)) rows.push({ id: b.id, chat: b.id, text: b.line, by: b.name, c: b.color ?? '#F4F4F4' })
  if (last && Date.now() - last.updated < 43_200_000) rows.push({ id: last.id, text: last.title, by: 'Fortsätt', c: '#5C5C5C' })
  return rows.slice(0, 3)
}

/** Frågar i chatten som är öppen, eller börjar en ny. */
export function ask(text, more = {}) { if (!s.chat) { s.chat = uuid(); s.drafts[s.chat] = ''; s.drafts.ny = ''; s.bags.ny = [] } send(s.chat, text, more) }

const Photo = ({ id, data }) => html`<img src=${data ? 'data:image/jpeg;base64,' + data : 'bild/' + id} alt="Din bild" style="display: block; width: 100%; max-height: 300px; object-fit: cover; border-radius: 14px" />`
export const Sent = ({ m }) => html`${m.photos?.map(id => html`<${Photo} id=${id} data=${m.shown?.[id]} />`)}${m.files?.map(f => html`<span style="display: block; font-size: 15px; color: #A6A6A6">${f}</span>`)}${m.text.trim()}`
export const Failed = ({ m, chat }) => m.failed ? html`<button onClick=${() => again(chat, m.id)} style="align-self: flex-end; max-width: 86%; min-height: 44px; margin: -10px 0 0; padding: 0; background: none; border: 0; color: #A6A6A6; font-size: 14px; line-height: 1.35; text-align: right">${m.waits ? 'Skickas så fort jag når servern. Tryck för att försöka nu.' : `${m.failed} Tryck för att försöka igen.`}</button>` : null

const round = 'width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: inherit; padding: 0'

/** Raden ovanför svaret. Medan det dröjer: svärmen och vad som händer. Sedan hur länge det tog, och ett tryck visar stegen. */
class Work extends Component {
  state = { open: null }; first = this.props.live
  render({ live, doing, steps = [], took, deep }, { open }) {
    const more = steps.length > (live ? 1 : 0), shown = more && !!(open ?? (deep && live))
    return html`<div class=${'jobb' + (this.first ? ' borjar' : '')}><button type="button" aria-expanded=${more ? shown : undefined} disabled=${!more} onClick=${() => { tap('val'); this.setState({ open: !shown }) }} class=${live ? 'pagar' : ''}>
<span class="svarm"><${Shown} when=${live} ms=${320}>${() => html`<${Dots} size=${24} />`}<//></span>
<span aria-live="polite"><${Swap} text=${live ? doing : took ? `Tänkte i ${took < 60 ? took + ' s' : Math.floor(took / 60) + ' min ' + took % 60 + ' s'}` : 'Tänkte'} kind=${live ? 'glans' : ''} /></span>
<svg class=${'vinkel' + (more ? shown ? ' ner-at' : '' : ' borta')} aria-hidden="true" width="7" height="12" viewBox="0 0 10 18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button>
<div class=${'veck' + (shown ? ' uppe' : '')} aria-hidden=${!shown}><div><div style="padding: 10px 0 2px 1px"><${Steps} steps=${steps} run=${live} /></div></div></div></div>`
  }
}

/** Det Hugin la på minnet i svaret. Ett tryck visar allt den minns, och Ångra glömmer det direkt. */
class Kept extends Component {
  state = { gone: false, shut: false, fault: '' }
  undo = () => {
    const { m, chat, id } = this.props
    tap('latt'); this.setState({ gone: true, fault: '' })
    erase('minnen/' + id).then(() => { setTimeout(() => this.setState({ shut: true }), 1200); setTimeout(() => forgot(chat, m.id, id), 1650) }, error => this.setState({ gone: false, fault: error.message }))
  }
  render({ text }, { gone, shut, fault }) {
    return html`<div class=${'veck' + (shut ? '' : ' uppe')}><div class="minnet"><button onClick=${() => go('andra', { bot: 'hugin', to: 'minnen' })} aria-description="Visa allt Hugin minns"><svg aria-hidden="true" width="18" height="18" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" style="flex: none"><path d="M5.500 3h9v14L10 13.600 5.500 17Z" /></svg><span><${Swap} text=${fault || (gone ? 'Glömt' : 'Lagt på minnet: ' + text)} /></span></button>${!gone && html`<button onClick=${this.undo}>Ångra</button>`}</div></div>`
  }
}

/** Ett svar, från första pricken till knapparna under. Det är samma ruta hela vägen, så att inget hoppar när det blir klart. */
class Answer extends Component {
  constructor(props) { super(props); const { run } = props; this.live = { late: [] }; this.state = run ? { n: run.shown ?? 0, still: false } : { n: Infinity, still: true } }
  componentDidMount() { if (!this.state.still) this.pump() }
  componentWillUnmount() { clearTimeout(this.timer) }
  signs({ run, last, m }) { return run ? [run.steps.map(x => x.id + x.t + x.klar), run.typing, !!run.text].join() : last + (m.cards?.[0]?.state ?? '') + (m.steps?.length ?? 0) }
  shouldComponentUpdate(next, state) { const signs = this.signs(next), other = signs !== this.sign || next.m !== this.props.m || state.n !== this.state.n || state.still !== this.state.still; this.sign = signs; return other }
  /** Claude skickar texten i klumpar. Här skrivs den jämnt, lite fortare ju mer som väntar. */
  pump = () => {
    const { run, m } = this.props, text = run ? run.text : m.text ?? '', { n } = this.state
    if (n < text.length) {
      const near = n + Math.max(4, Math.ceil((text.length - n) * .13)), gap = text.slice(near).search(/\s/), to = gap >= 0 ? near + gap : run ? Math.max(n, text.search(/\s\S*$/)) : text.length
      if (to > n) { if (run) run.shown = to; this.setState({ n: to }) }
    } else if (!run) { this.timer = setTimeout(() => this.setState({ still: true }), 900); return }
    this.timer = setTimeout(this.pump, 50)
  }
  render({ m, run, chat, last, redo, took }, { n, still }) {
    const all = run ? run.text : m.text ?? '', over = !run && n >= all.length, shown = over ? all : tidy(all.slice(0, n)), started = !!shown
    const rows = run ? run.steps.map((x, i, list) => [x.k, i < list.length - 1 || run.typing ? x.klar ?? x.t : x.t]) : (m.steps ?? []).filter(x => !x[2]?.minne), kept = over ? (m.steps ?? []).filter(x => x[2]?.minne) : [], deep = run && run.deep, doing = run?.steps.at(-1)?.t ?? modeNow().doing
    const waits = !!run && !started, seconds = run?.took ?? took, soft = still ? '' : 'ny'
    return html`<div data-m=${m?.id} style="display: flex; flex-direction: column; gap: 12px">
      ${(waits || seconds || rows.length > 0) && html`<${Work} live=${waits} doing=${doing} steps=${rows} took=${seconds} deep=${deep} />`}
      ${started && html`<div style="font-size: 17px; line-height: 1.5; color: #ECECEC"><${Text} text=${shown} live=${still ? null : this.live} /></div>`}
      ${run && started && !run.typing && html`<${Work} live doing=${doing} />`}
      ${over && (m.fault || m.stopped) && html`<p class=${soft} style="margin: 0; font-size: 16px; line-height: 1.45; color: #A6A6A6">${m.fault ?? 'Du avbröt svaret.'}</p>`}
      ${over && m.sources && html`<div class=${soft} style="display: flex; flex-direction: column; gap: 2px">${m.sources.map(({ title, url }) => html`<a href=${url} onClick=${e => { e.preventDefault(); call('oppna', { url }) }} style="min-height: 32px; display: flex; align-items: center; font-size: 15px; color: #A9B8FF; text-decoration: none"><span style="overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${title}</span></a>`)}</div>`}
      ${kept.length > 0 && html`<div class=${soft}>${kept.map(([, , { minne, text }]) => html`<${Kept} key=${minne} id=${minne} text=${text} m=${m} chat=${chat} />`)}</div>`}
      ${over && html`<div class=${still ? '' : 'rad sist'} style="display: flex; align-items: center; margin-left: -12px; color: #9A9A9A">
        <${Copy} text=${m.text} />
        <button aria-label="Läs upp svaret" onClick=${() => go('rost', { chat, say: m.text })} style=${round}><svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 8v4h3l4 3.5v-11L6 8H3ZM13.500 7.5a3.500 3.5 0 0 1 0 5M15.800 5a7 7 0 0 1 0 10" /></svg></button>
        ${last && html`<button class="snurra" aria-label="Svara om" onClick=${redo} style=${round}><svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M16.500 10a6.500 6.5 0 1 1-2-4.7L16.500 7M16.500 3v4h-4" /></svg></button>`}
      </div>`}
    </div>`
  }
}
function Copy({ text }) {
  const [done, set] = useState(false)
  return html`<button aria-label=${done ? 'Kopierat' : 'Kopiera svaret'} onClick=${() => { call('kopiera', { text }); tap('latt'); set(true); setTimeout(() => set(false), 1500) }} class=${'kopia' + (done ? ' klart' : '')} style=${round}>
<svg aria-hidden="true" width="19" height="19" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><rect x="7" y="7" width="10" height="10" rx="2.5" /><path d="M13 4.5A1.500 1.5 0 0 0 11.5 3h-7A1.500 1.5 0 0 0 3 4.5v7A1.500 1.5 0 0 0 4.500 13" /></svg>
<svg aria-hidden="true" width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12.5 4.5 4.5L19 7.5" /></svg></button>`
}

/** Den tomma chatten. Bilden ritas när den kommer, och försvinner när man frågar något. Nästa nya chatt får en annan. */
function Start({ gone, bag }) {
  const sky = useRef(), typing = useRef(), party = !art.only && newYear(), id = party ? '' : picture(gone), colors = s.flock.bots.map(b => b.color).filter(Boolean)
  useEffect(() => { if (gone) art.next = true; else keep() }, [gone, id])
  // Ett tryck bredvid stänger tangentbordet. Är det redan nere får bilden en vindpust, och på nyårskvällen far det upp en raket där man tryckte.
  const press = e => { document.activeElement?.blur(); const box = !typing.current && !e.target.closest('button') && sky.current?.base.getBoundingClientRect(); if (box) sky.current.fire(e.clientX - box.x, e.clientY - box.y, colors.length ? colors : WARM) }
  return html`<div class=${'start' + (gone ? ' ut' : '')} inert=${gone} style="position: absolute; inset: 0; display: flex; flex-direction: column; justify-content: flex-end; padding: 0 20px 16px" onPointerDown=${() => { typing.current = !!document.activeElement?.closest('.falt') }} onClick=${press}>
<div class=${'penna' + (party ? ' nyar' : id === 'fjadern' ? '' : ' motiv') + (bag ? '' : ' goms')} hidden=${bag} aria-hidden="true" style="position: absolute; left: 50%; margin-left: -195px; top: -56px; width: 390px; height: 500px; pointer-events: none">${party ? html`<${Sky} ref=${sky} colors=${colors.length ? colors : WARM} />` : id !== 'fjadern' ? html`<${Art} key=${id} ref=${sky} id=${id} />` : html`<svg width="390" height="500" viewBox="0 0 390 500" style="display: block"><g transform="rotate(28 195 250)" fill="none" stroke-linecap="round"><path class="stralar" d=${FEATHER.d} stroke="#8A8A8A" stroke-width="1" /><path class="skaft" pathLength="1" d=${FEATHER.r} stroke="#F4F4F4" stroke-width="2" /></g></svg>`}</div>
${party && html`<p class="nytt-ar" style="position: relative; margin: 0 0 6px; font-size: 19px; font-weight: 500; color: #A6A6A6">Gott nytt år.</p>`}
<h1 style="position: relative; margin: 0 0 14px; font-size: 42px; line-height: 1.05; font-weight: 500; letter-spacing: -0.025em">Vad undrar du?</h1>
<div class="rad" style="position: relative; display: flex; flex-direction: column">
${ahead().map(r => html`<button key=${r.id} onClick=${() => { tap('val'); if (r.chat) go('bot', { chat: r.chat }); else openMain(r.id) }} style="min-height: 48px; display: flex; align-items: center; gap: 12px; padding: 0; background: none; border: 0; border-top: 1px solid #262626; color: #F4F4F4; font-size: 16px; text-align: left"><span aria-hidden="true" style=${`flex: none; width: 8px; height: 8px; border-radius: 4px; background: ${r.c}`}></span><span style="flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${r.text}</span><span style="flex: none; font-size: 14px; color: #9A9A9A">${r.by}</span></button>`)}
</div></div>`
}

const Question = ({ m, chat, first, lift }) => html`<div data-m=${m.id} class=${m.fresh && Date.now() - m.fresh < 900 ? first ? 'stiger' : 'ny' : ''} style="align-self: flex-end; max-width: 82.86%; display: flex; flex-direction: column; gap: 14px"><p class="fraga" ...${hold(el => lift(m, el))} style="align-self: flex-end; max-width: 100%; box-sizing: border-box; margin: 0; padding: 11px 16px; background: #1F1F1F; border-radius: 22px 22px 6px 22px; font-size: 17px; line-height: 1.4; white-space: pre-wrap; display: flex; flex-direction: column; gap: 8px"><${Sent} m=${m} /></p><${Failed} m=${m} chat=${chat} /></div>`

/** Varje fråga med sina svar. Den senaste får hela skärmen, så att den kan ligga överst. */
function turns(thread) {
  const all = []
  for (const m of thread) if (m.role === 'du' || !all.length) all.push({ id: m.id, rows: [m] }); else all.at(-1).rows.push(m)
  return all
}

function Talk({ menu }) {
  const [sheet, setSheet] = useState(false), [adding, setAdding] = useState(false), [held, setHeld] = useState(null), field = useRef()
  const chat = s.chat, key = chat ?? 'ny', thread = chat ? s.threads[chat] ?? [] : [], run = chat && s.runs[chat]
  const draft = s.drafts[key] ?? '', bag = s.bags[key] ?? [], filled = !!draft.trim() || bag.length > 0
  const question = thread.findLast(m => m.role === 'du'), answers = thread.filter(m => m.role === 'nous'), empty = !thread.length && !run, all = turns(thread), edit = s.edits[key]
  const submit = () => { if (!filled) return; document.activeElement?.blur(); tap('latt'); if (edit) return change(chat, edit.id, draft.trim()); ask(draft.trim(), { photos: bag.filter(b => b.kind === 'bild').map(({ id, data }) => ({ id, data })), files: bag.filter(b => b.kind === 'fil').map(({ name, text }) => ({ name, text })) }) }
  const attach = async () => { setAdding(true); const more = await call('bifoga').catch(() => null); setAdding(false); if (more?.length) { s.bags[key] = [...bag, ...more.map(m => ({ id: uuid(), ...m }))].slice(0, 6); changed(); field.current?.focus() } }
  // Texten går tillbaka till fältet, och det man höll på att skriva kommer tillbaka om man ångrar sig.
  const redo = m => { s.edits[key] = { id: m.id, was: draft }; s.drafts[key] = m.text; changed(); field.current?.focus(); requestAnimationFrame(() => field.current?.setSelectionRange(m.text.length, m.text.length)) }
  const quit = () => { tap('val'); s.drafts[key] = edit.was; delete s.edits[key]; changed() }
  const pick = id => { s.mode = id; tap('val'); keep(); changed(); setTimeout(() => setSheet(false), 170) }
  // Kom man hit genom en genväg står markören redan i fältet.
  useEffect(() => { if (s.write) { s.write = false; setSheet(false); field.current?.focus() } })
  return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; display: flex; align-items: center; justify-content: space-between; padding: ${top(44)} 12px 8px`}>
<button aria-label="Öppna menyn" onClick=${menu} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; border-radius: 22px; padding: 0"><svg class="streck" aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M3 7.5h16" /><path d="M3 14.5h10" /></svg></button>
<button onClick=${() => { document.activeElement?.blur(); setSheet(true) }} style="height: 44px; display: flex; align-items: center; gap: 6px; padding: 0 14px; background: none; border: 0; color: #F4F4F4; font-size: 17px; font-weight: 600; border-radius: 22px"><${Swap} text=${modeNow().name} /><svg class=${'vinkel' + (sheet ? ' upp-at' : '')} aria-hidden="true" width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="#9A9A9A" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M2.500 4.5 6 8l3.500-3.5" /></svg></button>
<span class=${'dyker' + (empty ? '' : ' upp')}><button aria-label="Ny chatt" disabled=${empty} onClick=${() => { tap('latt'); newChat() }} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; border-radius: 22px; padding: 0"><${Edit} s=${22} /></button></span>
</header>
${s.lost && html`<p class="ny" role="status" style="margin: 0 20px 4px; font-size: 14px; line-height: 1.35; color: #A6A6A6; text-align: center">Jag når inte servern. Det du ser är sparat.</p>`}
<div style="flex: 1; min-height: 0; position: relative; display: flex; flex-direction: column">
<${Shown} when=${empty} ms=${420}>${gone => html`<${Start} gone=${gone} bag=${bag.length > 0} />`}<//>
${!empty && html`<${Scroll} key=${chat} id=${chat} find=${s.find?.chat === chat && s.find.id} found=${() => { s.find = null }} asked=${s.asked[chat]} mark=${thread.length + (run ? run.text.length + 1 : 0)} style="gap: 26px; padding: 12px 20px 20px">
${all.map((t, i) => { const last = i === all.length - 1; return html`<section key=${t.id} class=${edit?.id === t.id ? 'andras' : ''} style=${`display: flex; flex-direction: column; gap: 22px; ${last && s.asked[chat] === t.id ? 'min-height: var(--rum)' : ''}`}>
${[...t.rows.map(m => m.role === 'du' ? html`<${Question} key=${m.id} m=${m} chat=${chat} first=${!i} lift=${(m, el) => { tap('latt'); setHeld({ ...lifted(m, el), last: m === question }) }} />` : m.role === 'nous' ? html`<${Answer} key=${s.same[m.id] ?? m.id} m=${m} took=${s.took[m.id]} chat=${chat} last=${!run && m === answers.at(-1) && question} redo=${() => { tap('latt'); again(chat, question.id) }} />` : null), last && run && html`<${Answer} key=${'svar' + run.id} run=${run} chat=${chat} />`]}</section>` })}
${!all.length && run && html`<${Answer} key=${'svar' + run.id} run=${run} chat=${chat} />`}
<//>`}
</div>
<div class="bas"><form class="falt" onSubmit=${e => { e.preventDefault(); submit() }} style="position: relative; margin: 0 10px 22px; padding: 6px 8px 8px; background: #161616; border: 1px solid #2B2B2B; border-radius: 28px">
${edit && html`<div class="andrar"><span>Ändrar din fråga</span><button type="button" aria-label="Ångra ändringen" onClick=${quit}><svg aria-hidden="true" width="14" height="14" viewBox="0 0 16 16" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="m3 3 10 10M13 3 3 13" /></svg></button></div>`}
${bag.length > 0 && html`<div style="display: flex; flex-wrap: wrap; gap: 8px; padding: 6px 6px 4px">${bag.map(b => html`<button type="button" class="popp" key=${b.id} aria-label=${'Ta bort ' + (b.name ?? 'bilden')} onClick=${() => { s.bags[key] = bag.filter(x => x !== b); changed() }} style="height: 56px; display: flex; align-items: center; padding: 0; background: #262626; border: 0; border-radius: 14px; overflow: hidden; color: #F4F4F4; font-size: 15px">${b.kind === 'bild' ? html`<img alt="" src=${'data:image/jpeg;base64,' + b.data} style="display: block; width: 56px; height: 56px; object-fit: cover" />` : html`<span style="padding: 0 14px; max-width: 180px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${b.name}</span>`}</button>`)}</div>`}
<${Grow} label="Fråga vad som helst" value=${draft} high=${46} focus=${field} input=${v => { s.drafts[key] = v; changed() }} submit=${submit} style="display: block; width: 100%; padding: 12px" />
<div style="display: flex; align-items: center; gap: 6px">
<button type="button" aria-label="Bifoga fil" onClick=${attach} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #D0D0D0; border-radius: 22px; padding: 0"><svg class=${'plus' + (adding ? ' vand' : '')} aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></button>
<span style="flex: 1"></span>
<${Act} at=${filled ? 'skicka' : run ? 'stopp' : 'prata'} talk=${() => go('rost', { chat })} stop=${() => { tap('latt'); halt(chat) }} />
</div>
</form></div>
<${Sheet} open=${sheet} close=${() => setSheet(false)} label="Välj läge">
<h2 style="margin: 0 12px 10px; font-size: 22px; font-weight: 500; letter-spacing: -0.015em">Hur ska jag svara?</h2>
<div class="rad rulle" style="max-height: calc(100dvh - 210px); overflow-y: auto; overscroll-behavior: contain; scrollbar-width: none">${modes().map(({ id, name, about, ai }) => html`<button key=${id} aria-pressed=${id === modeNow().id} onClick=${() => pick(id)} style="width: 100%; min-height: 62px; display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 10px 12px; background: none; border: 0; color: #F4F4F4; text-align: left"><span style="display: flex; flex-direction: column; gap: 3px"><span style="font-size: 17px; font-weight: 600">${name}${ai && html`<span style="margin-left: 8px; font-size: 13px; font-weight: 400; color: #9A9A9A">${ai}</span>`}</span><span style="font-size: 15px; color: #A6A6A6">${about}</span></span><svg class=${'bock' + (id === modeNow().id ? ' ja' : '')} aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="#A9B8FF" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" style="flex: none"><path pathLength="1" d="m4 10.5 4 4 8-9" /></svg></button>`)}</div>
<//>
<${Shown} when=${!!held} ms=${200}>${gone => html`<${Palette} at=${held} gone=${gone} close=${() => setHeld(null)} edit=${held?.last && held.m.text ? redo : null} />`}<//>
</div>`
}

/** Chatten med sidochattarna bakom sig. */
export const Chat = () => html`<${Drawer} menu=${Menu} visits=${s.visits}>${open => html`<${Talk} menu=${open} />`}<//>`
