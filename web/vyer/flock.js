import { html, useRef, useState } from '../lib/preact.js'
import { call, post, tap } from '../lib/brygga.js'
import { Back, Fagel, Field, Heaps, PAGE, Screen, Shown, Steps, Swap, hold, top } from '../lib/delar.js'
import { lift } from '../lib/rorelse.js'
import { again, approve, back, botOf, changed, dropBot, dropGroup, go, groupOf, halt, look, moodOf, perch, react, refresh, s, screenOf, send, trouble } from '../lib/lager.js'
import { Bubble, bubbles } from '../lib/text.js'
import { brief, clock, when } from '../lib/tid.js'
import { Scroll } from '../lib/rulla.js'
import { Palette, Smiles, lifted } from '../lib/reaktion.js'
import { Failed, Sent } from './chatt.js'

const COUNT = ['', 'En sak', 'Två saker', 'Tre saker', 'Fyra saker', 'Fem saker', 'Sex saker', 'Sju saker', 'Åtta saker', 'Nio saker', 'Tio saker', 'Elva saker', 'Tolv saker']
const Trouble = () => s.trouble ? html`<p role="alert" onClick=${() => { s.trouble = ''; changed() }} style="margin: 0 20px 10px; font-size: 14px; line-height: 1.35; color: #A6A6A6; text-align: center">${s.trouble}</p>` : null

function Row({ r, group }) {
  const run = Object.values(s.runs).find(x => group ? s.runs[r.id] === x : x.by === r.id && !x.main), busy = r.state === 'jobbar' || !!run
  const time = r.cards ? 'Väntar på dig' : busy ? 'Jobbar' : r.state === 'behöver' ? 'Behöver dig' : r.state === 'sover' ? 'Sover' : r.at ? brief(r.at) : ''
  const line = run ? (run.typing ? 'Skriver svar' : run.steps.at(-1)?.t ?? 'Tänker') : r.line
  const more = async () => {
    const drop = { text: `Ta bort ${r.name}`, danger: true, run: () => (group ? dropGroup : dropBot)(r.id).catch(trouble) }
    const items = group ? [drop] : [{ text: 'Gör jobbet nu', run: () => post(`bottar/${r.id}/kor`).then(refresh).catch(trouble) }, { text: 'Ändra', run: () => go('andra', { bot: r.id }) }, ...(r.id === 'hugin' ? [] : [drop])]
    items[await call('meny', { title: r.name, items: items.map(({ text, danger }) => ({ text, danger })) })]?.run()
  }
  return html`<button ...${hold(more)} onClick=${e => { if (!e.currentTarget.held) go('bot', { chat: r.id, ...(!group && lift(e.currentTarget) && { lands: true }) }) }} style="width: 100%; height: 76px; display: flex; align-items: center; gap: 14px; padding: 0 10px; background: none; border: 0; color: #F4F4F4; text-align: left">
    ${group ? html`<span aria-hidden="true" style="flex: none; width: 50px; display: grid; grid-template-columns: 1fr 1fr; gap: 2px">${r.members.slice(0, 4).map(id => { const g = look(id); return html`<${Fagel} key=${id} shape=${g.shape} tint=${g.c} mood="vila" size=${24} />` })}</span>`
      : html`<${Fagel} shape=${r.figure} tint=${r.color} mood=${moodOf(r.id)} size=${50} />`}
    <span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 3px"><span style="display: flex; align-items: center; gap: 8px; font-size: 17px; font-weight: 600"><span style="flex: 1; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${r.name}</span>${busy && html`<svg aria-hidden="true" width="18" height="14" viewBox="0 0 18 14" stroke=${group ? '#F4F4F4' : r.color} stroke-width="2" stroke-linecap="round" style="flex: none"><path class="barb" d="M2 4v6" /><path class="barb" style="animation-delay: -.4s" d="M6.700 2v10" /><path class="barb" style="animation-delay: -.2s" d="M11.300 2v10" /><path class="barb" style="animation-delay: -.3s" d="M16 4v6" /></svg>`}<span style=${`font-size: 14px; font-weight: 400; color: ${r.cards || (r.state === 'behöver' && !busy) ? '#F4F4F4' : '#9A9A9A'}`}><${Swap} text=${time} /></span></span><span style="overflow: hidden; font-size: 15px; color: #A6A6A6; text-overflow: ellipsis; white-space: nowrap"><${Swap} text=${line} cut /></span></span></button>`
}

export function Flock() {
  const { bots, groups, waiting } = s.flock, draft = s.drafts.flock ?? ''
  const rows = [...bots.slice(0, 1), ...groups.map(g => ({ ...g, group: true })), ...bots.slice(1)]
  // Skriver man här går det till Hugin.
  const say = text => { s.drafts.flock = ''; go('bot', { chat: 'hugin' }); send('hugin', text) }
  return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; background: #000; display: flex; align-items: center; justify-content: space-between; padding: ${top(48)} 20px 14px`}><h1 style="margin: 0; font-size: 38px; line-height: 1.1; font-weight: 500; letter-spacing: -0.025em">Flocken</h1><button aria-label="Ny bot" onClick=${() => go('nybot')} style="width: 46px; height: 46px; display: grid; place-items: center; background: #F4F4F4; color: #000; border: 0; border-radius: 23px; padding: 0"><svg aria-hidden="true" width="20" height="20" viewBox="0 0 20 20" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 3.5v13M3.500 10h13" /></svg></button></header>
${s.lost && html`<p role="status" style="margin: -8px 20px 10px; font-size: 14px; line-height: 1.35; color: #A6A6A6">Jag når inte servern. Det du ser är sparat.</p>`}
<main style="flex: 1; min-height: 0; overflow-y: auto; padding: 0 10px" onClick=${e => { if (!e.target.closest('button')) document.activeElement?.blur() }}>
${waiting.length > 0 && html`<button onClick=${() => go('bot', { chat: waiting[0].chat })} style="width: 100%; min-height: 56px; display: flex; align-items: center; justify-content: space-between; margin: 0 0 8px; padding: 0 18px; background: #F4F4F4; color: #000; border: 0; border-radius: 20px; font-size: 17px; font-weight: 600; text-align: left">${COUNT[waiting.length] ?? waiting.length + ' saker'} väntar på ditt ja<svg aria-hidden="true" width="10" height="18" viewBox="0 0 10 18" fill="none" stroke="#000" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button>`}
<div class="rad">${rows.map(r => html`<${Row} key=${r.id} r=${r} group=${r.group} />`)}</div>
</main>
<div class="bas" style="padding-top: 8px"><${Trouble} /><${Field} label="Säg vad du behöver, Hugin fördelar" value=${draft} input=${v => { s.drafts.flock = v; changed() }} submit=${say} talk=${() => go('rost', { chat: 'hugin' })} /></div>
</div>`
}

/** Tiden visas först och när det har gått en stund. */
const GAP = 30 * 60_000
const label = m => m.role === 'rutin' ? (m.text.startsWith('Påminnelse') ? 'Påminnelse, i' : /\d\d\.\d\d$/.test(m.text) ? 'Rutin, i' : m.text === 'Nu' ? 'I' : m.text + ', i') : 'I'
const said = (m, text) => { const word = label(m); return word === 'I' ? text : /^I /.test(text) ? word + text.slice(1) : word.slice(0, -1) + text }
const box = 'margin: 0; padding: 10px 16px; box-sizing: border-box; background: #161616; font-size: 16px; line-height: 1.42; color: #ECECEC'

function By({ who, mood, children }) {
  return html`<div style="align-self: flex-start; max-width: 92%; display: flex; align-items: flex-end; gap: 8px"><${Fagel} shape=${who.shape} tint=${who.c} mood=${mood ?? 'vila'} size=${34} /><div style="min-width: 0; display: flex; flex-direction: column; gap: 6px; align-items: flex-start"><p style=${`margin: 0 0 -2px 16px; font-size: 14px; font-weight: 600; color: ${who.c}`}>${who.name}</p>${children}</div></div>`
}
const DAY = at => new Date(at).toLocaleDateString('sv-SE', { weekday: 'long', day: 'numeric', month: 'long' }).replace(/^./, c => c.toUpperCase())
function Card({ chat, m, c, group }) {
  if (c.state === 'bytt' || c.state === 'bort') return null
  const edit = () => { s.drafts[chat] = (group ? `@${look(m.by).name} ` : '') + 'Ändra svaret så att '; changed(); requestAnimationFrame(() => { const el = document.querySelector('.falt textarea'); el?.focus(); el?.setSelectionRange(el.value.length, el.value.length) }) }
  const quote = c.kind === 'kalender' && c.start ? `${DAY(c.start)}, ${clock(c.start)} till ${clock(c.end)}${c.place ? '\n' + c.place : ''}\n${c.quote}` : c.quote
  return html`<section style="max-width: 460px; padding: 16px 16px 14px; background: #F4F4F4; color: #000; border-radius: 22px"><h2 style="margin: 0; font-size: 17px; line-height: 1.3; font-weight: 600">${c.title}</h2><p class="text" style="margin: 6px 0 14px; font-size: 16px; line-height: 1.4; color: #3D3D3D; white-space: pre-line">${quote}</p>
<div class=${'kortval' + (c.state === 'väntar' ? '' : ' klart')}><button class="ja" disabled=${c.state !== 'väntar'} onClick=${() => { call('kann', { kind: 'latt' }); approve(chat, m, c) }}><svg aria-hidden="true" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12.5 4.5 4.5L19 7.5" /></svg><${Swap} text=${c.state === 'väntar' ? c.yes : 'Godkänt'} /></button><button class="andra" aria-hidden=${c.state !== 'väntar'} disabled=${c.state !== 'väntar'} onClick=${edit}>Ändra</button></div></section>`
}

/** Så många rader syns medan en bot jobbar. När den är klar samlas allt. */
const LIVE = 3
function Message({ m, chat, group, lift }) {
  const who = m.by ? look(m.by) : look(group ? 'hugin' : chat), fresh = m.fresh && Date.now() - m.fresh < 900
  if (m.role === 'du') return html`<p data-m=${m.id} ...${lift && m.text ? hold(e => lift(m, e)) : {}} class=${'fraga' + (fresh ? ' fran-mig' : '')} style=${`align-self: flex-end; max-width: 78%; margin: 0; padding: 10px 16px; box-sizing: border-box; background: #333333; border-radius: 22px 22px 6px 22px; font-size: 16px; line-height: 1.4; white-space: pre-wrap; display: flex; flex-direction: column; gap: 8px${m.react ? '; position: relative; margin-bottom: 12px' : ''}`}><${Sent} m=${m} /><${Smiles} m=${m} side="vanster" /></p><${Failed} m=${{ ...m, failed: m.failed }} chat=${chat} />`
  if (m.role === 'byte') return html`<p style="display: flex; align-items: center; gap: 10px; margin: 0; font-size: 15px; color: #A6A6A6"><span style="flex: 1; height: 1px; background: #2B2B2B"></span>${m.text}<span style="flex: 1; height: 1px; background: #2B2B2B"></span></p>`
  if (m.role === 'ge') return html`<${By} who=${who}><div class="bubbla" data-m=${m.id} style=${box + '; border-radius: 22px 22px 22px 6px'}><${Sent} m=${m} /></div><//>`
  if (m.role !== 'nous') return null
  const parts = m.text ? bubbles(m.text) : [], inset = group ? '58px' : '4px'
  // Länkar ska inte öppnas när man släpper efter att ha hållit inne.
  const press = lift ? { ...hold(e => lift(m, e)), onClickCapture: e => { if (e.currentTarget.held) { e.preventDefault(); e.stopPropagation(); e.currentTarget.held = false } } } : {}
  const say = parts.map((p, i) => { const badge = i === parts.length - 1 && m.react; return html`<div key=${i} data-m=${i ? undefined : m.id} ...${press} class=${'bubbla' + (fresh ? ' fran-bot' : '')} style=${`${box}; position: relative; ${group ? '' : 'align-self: flex-start; max-width: 86%; '}border-radius: 22px 22px 22px 6px${badge ? '; margin-bottom: 12px' : ''}`}><${Bubble} parts=${p} />${badge && html`<${Smiles} m=${m} />`}</div>` })
  return html`
${m.steps && html`<div style=${`padding-left: ${inset}`}><${Heaps} steps=${m.steps} /></div>`}
${say.length > 0 && (group ? html`<${By} who=${who} mood=${s.glad === m.by && m === s.threads[chat].at(-1) ? 'klar' : 'vila'}>${say}<//>` : say)}
${m.sources && html`<div style=${`display: flex; flex-direction: column; padding-left: ${group ? '58px' : '16px'}`}>${m.sources.map(({ title, url }) => html`<a href=${url} onClick=${e => { e.preventDefault(); call('oppna', { url }) }} style="min-height: 32px; display: flex; align-items: center; font-size: 15px; color: #A9B8FF; text-decoration: none"><span style="overflow: hidden; text-overflow: ellipsis; white-space: nowrap">${title}</span></a>`)}</div>`}
${(m.fault || m.stopped) && html`<p style=${`margin: 0; padding-left: ${inset}; font-size: 15px; line-height: 1.35; color: #A6A6A6`}>${m.fault ?? 'Du avbröt svaret.'}</p>`}
${m.cards?.map(c => html`<${Card} key=${c.id} chat=${chat} m=${m} c=${c} group=${group} />`)}`
}

export function Bot({ chat }) {
  const group = groupOf(chat), bot = botOf(chat), run = s.runs[chat], thread = s.threads[chat] ?? [], draft = s.drafts[chat] ?? '', field = useRef(), [held, setHeld] = useState(null)
  const name = (group ?? bot)?.name ?? '', members = group ? group.members : [chat]
  const at = group && /@([a-zåäö]*)$/i.exec(draft)
  const picks = at ? members.map(look).filter(b => b.name.toLowerCase().startsWith(at[1].toLowerCase())) : []
  const steps = run?.steps.map((x, i, all) => [x.k, i === all.length - 1 && !run.typing ? x.t : x.klar ?? x.t]).slice(-LIVE) ?? []
  // Färdiga stycken visas medan resten skrivs.
  const ready = run?.typing ? run.text.slice(0, Math.max(0, run.text.lastIndexOf('\n\n'))) : ''
  // Behöver boten hjälp på datorn står stegen därifrån kvar, med det den väntar på sist.
  const pc = group ? null : screenOf(chat), stuck = pc?.state === 'behover' && !run && pc.steps?.length > 0 && !thread.at(-1)?.cards
  const lift = (m, el) => { tap('latt'); setHeld(lifted(m, el)) }
  let last = 0
  return html`<div class="skarm" style=${PAGE}>
<header style=${`padding-top: ${top(44)}`}><div style="display: flex; align-items: flex-end; justify-content: space-between; margin: 0 16px; border-bottom: 2px solid #F4F4F4"><button aria-label="Tillbaka till flocken" onClick=${back} style="width: 44px; height: 44px; margin: 0 0 8px -8px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Back} /></button><div style="display: flex" onClick=${() => { if (!group) go('andra', { bot: chat }) }}>${members.map(id => { const b = look(id); return html`<${Fagel} key=${id} shape=${b.shape} tint=${b.c} mood=${perch(id, draft)} size=${72} lands=${!group} />` })}</div><button aria-label="Öppna flockens dator" onClick=${() => go('dator', { bot: chat })} style="width: 44px; height: 44px; margin: 0 -8px 8px 0; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Screen} /></button></div><h1 style="margin: 9px 0 0; font-size: 18px; line-height: 1.2; font-weight: 600; text-align: center">${group ? name : html`<button aria-label=${name} aria-description="Ändra boten" onClick=${() => go('andra', { bot: chat })} class="namnet">${name}<svg aria-hidden="true" width="8" height="12" viewBox="0 0 10 18" fill="none" stroke="#9A9A9A" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m2 3 6 6-6 6" /></svg></button>`}</h1><p style="margin: 1px 0 0; font-size: 14px; line-height: 1.3; color: #A6A6A6; text-align: center">${s.lost ? 'Jag når inte servern' : (group ?? bot)?.role}</p></header>
<${Scroll} id=${chat} find=${s.find?.chat === chat && s.find.id} found=${() => { s.find = null }} mark=${thread.length + ':' + steps.length + !!run?.typing + ready.length + ':' + (run?.asides ?? 0)} style="gap: 12px; padding: 14px 16px 14px">
${thread.map(m => {
    const line = m.role === 'rutin' || m.at - last > GAP
    last = m.at
    return html`${line && html`<p key=${m.id + 't'} style="align-self: center; margin: 0; font-size: 14px; color: #9A9A9A">${said(m, when(m.at))}</p>`}<${Message} key=${m.id} m=${stuck && m === thread.at(-1) && m.steps ? { ...m, steps: undefined } : m} chat=${chat} group=${!!group} lift=${lift} />`
  })}
${run?.asides > 0 && html`<div key="inpass" role="status" aria-label=${look(run.by).name + ' svarar'} style="display: flex; align-items: center; min-height: 44px"><${Fagel} shape=${look(run.by).shape} tint=${look(run.by).c} mood="skriver" size=${44} /></div>`}
${steps.length > 0 && html`<div role="status" style=${group ? 'padding-left: 58px' : 'padding-left: 4px'}><${Steps} steps=${steps} ids=${run.steps.slice(-LIVE).map(x => x.id)} run=${!run.typing} /></div>`}
${ready && html`<${Message} key="skriver" m=${{ id: 'skriver', role: 'nous', by: run.by, text: ready }} chat=${chat} group=${!!group} />`}
${run && (run.typing || !steps.length) && html`<div role="status" aria-label="Skriver" style="display: flex; align-items: center; min-height: 44px"><${Fagel} shape=${look(run.by).shape} tint=${look(run.by).c} mood=${run.typing ? 'skriver' : 'letar'} size=${44} /></div>`}
${stuck && html`<div role="status" style="padding-left: 4px"><${Steps} steps=${pc.steps.slice(-LIVE)} run /></div>`}
${pc && !run?.typing && html`<button onClick=${() => go('dator', { bot: chat })} style="align-self: flex-start; flex: none; height: 46px; display: flex; align-items: center; gap: 10px; padding: 0 20px 0 16px; background: #F4F4F4; color: #000; border: 0; border-radius: 23px; font-size: 16px; font-weight: 600"><${Screen} />${pc.state === 'behover' ? pc.button ?? 'Ta över' : 'Titta på'}</button>`}
<//>
<div class="bas"><${Trouble} />
${picks.length > 0 && html`<div role="group" aria-label="Välj en bot" style="display: flex; flex-wrap: wrap; gap: 6px; margin: 0 14px 10px">${picks.map(k => html`<button key=${k.id} onPointerDown=${e => e.preventDefault()} onClick=${() => { s.drafts[chat] = draft.replace(/@[a-zåäö]*$/i, '@' + k.name + ' '); changed(); field.current?.focus() }} style="height: 44px; display: flex; align-items: center; gap: 8px; padding: 0 14px 0 10px; background: #262626; border: 0; border-radius: 22px; color: #F4F4F4; font-size: 15px"><${Fagel} shape=${k.shape} tint=${k.c} mood="vila" size=${26} />${k.name}</button>`)}</div>`}
<${Field} label="Skriv ett meddelande" value=${draft} focus=${field} input=${v => { s.drafts[chat] = v; changed() }} submit=${text => send(chat, text)} talk=${() => go('rost', { chat })} stop=${run && !run.halted ? () => halt(chat) : null} /></div>
<${Shown} when=${!!held} ms=${200}>${gone => html`<${Palette} at=${held} gone=${gone} close=${() => setHeld(null)} pick=${held?.m.role === 'du' ? null : (m, e) => react(chat, m, e)} />`}<//>
</div>`
}
