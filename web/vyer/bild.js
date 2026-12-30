import { html, useEffect, useRef, useState } from '../lib/preact.js'
import { call, get, on, post } from '../lib/brygga.js'
import { Act, Back, Grow, PAGE, Picture, Rain, Swap, top } from '../lib/delar.js'
import { back, uuid } from '../lib/lager.js'

const FORMATS = [['4:5', 350 / 438, 'M4 2h10v14H4z', [1600, 2000]], ['1:1', 1, 'M3 3h12v12H3z', [2000, 2000]], ['16:9', 350 / 197, 'M2 4.500h14v9H2z', [2400, 1350]]]
const source = svg => 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg)
/** Det som ritas just nu, så att det går att lämna sidan under tiden. */
const now = { round: null, prompt: '', takes: [], busy: false, loaded: false }
const calm = () => { now.busy = false; now.takes = now.takes.map(({ old, ...t }) => t) }

/** Gör om teckningen till en vanlig bild i rätt form. */
async function picture(svg, [w, h]) {
  const img = new Image()
  img.src = source(svg.replace('<svg ', `<svg width="${w}" height="${h}" `))
  await img.decode()
  const canvas = Object.assign(document.createElement('canvas'), { width: w, height: h })
  canvas.getContext('2d').drawImage(img, 0, 0, w, h)
  return canvas.toDataURL('image/png').split(',')[1]
}

export function Bild() {
  const [, draw] = useState(0), [picked, setPicked] = useState(0), [format, setFormat] = useState(0), [prompt, setPrompt] = useState(now.prompt), [note, setNote] = useState(''), there = useRef(true)
  const again = () => { if (there.current) draw(n => n + 1) }
  const watch = async () => {
    let missed = 0
    while (now.busy) {
      try {
        const look = await get('motiv/' + now.round)
        // Den gamla omgången står kvar tills den första nya är klar.
        if (look.bilder.length) { const old = now.takes; now.takes = [0, 1, 2, 3].map(n => look.bilder.find(b => b.n === n) ?? (look.klar ? null : old[n])).filter(Boolean) }
        if (look.klar) { calm(); if (look.fel) setNote(look.fel); else call('kann', { kind: 'klar' }) }
        missed = 0
      } catch (error) { if (!error.lost || ++missed > 20) { calm(); if (there.current) setNote(error.message) } }
      again()
      if (now.busy) await new Promise(done => setTimeout(done, 1000))
    }
  }
  useEffect(() => {
    if (!now.loaded) get('motiv').then(last => { now.loaded = true; if ((last.bilder?.length || (last.runda && !last.klar)) && !now.round) { Object.assign(now, { round: last.runda, prompt: last.prompt, takes: last.bilder, busy: !last.klar }); if (there.current) setPrompt(p => p || last.prompt); if (now.busy) watch(); again() } }, error => { if (there.current) setNote(error.message) })
    return () => { there.current = false }
  }, [])
  const redraw = async () => {
    const text = prompt.trim()
    if (now.busy || !text) return
    document.activeElement?.blur(); setNote('')
    Object.assign(now, { round: uuid(), prompt: text, busy: true, takes: now.takes.map(t => ({ ...t, old: true })) }); setPicked(0); again()
    try { await post('motiv/' + now.round, { prompt: text }); watch() } catch (error) { calm(); setNote(error.message); again() }
  }
  const takes = now.takes, current = takes[picked] ?? takes[0], [, ratio] = FORMATS[format]
  const save = async () => { if (!current) return; const how = await call('bild', { data: await picture(current.svg, FORMATS[format][3]) }).catch(() => 'fel'); if (how === 'sparad') call('kann', { kind: 'klar' }); setNote(how === 'sparad' ? 'Bilden ligger bland dina foton.' : how === 'nekad' ? 'Jag får inte spara bland dina foton. Det går att ändra i Inställningar.' : 'Bilden gick inte att spara.') }
  return html`<div class="skarm" style=${PAGE}>
<header style=${`display: flex; align-items: center; justify-content: space-between; padding: ${top(40)} 12px 6px`}>
<button aria-label="Tillbaka till chatten" onClick=${back} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Back} /></button>
<h1 style="margin: 0; font-size: 17px; font-weight: 600">Skapa bild</h1>
<button aria-label="Spara bilden" onClick=${save} disabled=${!current} style=${`width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; padding: 0; color: ${current ? '#F4F4F4' : '#6A6A6A'}`}><svg aria-hidden="true" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M11 3.5V14M6.500 9.8 11 14l4.500-4.2M4 18.5h14" /></svg></button>
</header>
<main onClick=${e => { if (!e.target.closest('button')) document.activeElement?.blur() }} style="flex: 1; min-height: 0; overflow: hidden; display: flex; flex-direction: column; justify-content: space-evenly; padding: 0 20px">
<div style="aspect-ratio: 350 / 438; width: 100%; flex: 0 1 auto; min-height: 0; display: flex; align-items: center; justify-content: center">
${current ? html`<img key=${current.id} class="fram-bild" alt=${current.alt} src=${source(current.svg)} style=${`display: block; width: 100%; aspect-ratio: ${ratio}; max-height: 100%; object-fit: cover; border-radius: 20px; opacity: ${current.old ? 0.25 : 1}; transition: aspect-ratio .35s ease, opacity .3s ease`} />`
  : html`<div style=${`width: 100%; aspect-ratio: ${ratio}; max-height: 100%; box-sizing: border-box; position: relative; overflow: hidden; display: flex; flex-direction: column; align-items: center; justify-content: ${now.busy ? 'flex-end' : 'center'}; gap: 18px; padding: 24px; background: #161616; border-radius: 20px; transition: aspect-ratio .35s ease; font-size: 16px; line-height: 1.4; color: #A6A6A6; text-align: center`}>${now.busy ? html`<div class="ny" style="position: absolute; inset: 0"><${Rain} /></div><span role="status" style="position: relative; padding: 6px 16px; background: #161616; border-radius: 18px"><span class="glans">Ritar fyra förslag</span></span>` : html`<span style="color: #6A6A6A"><${Picture} s=${64} /></span>Beskriv något så ritar jag fyra förslag.`}</div>`}
</div>
<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px">
${[0, 1, 2, 3].map(i => { const t = takes[i], on = !!t && t === current; return html`<button key=${i} aria-label=${t?.alt ?? 'Tomt'} aria-pressed=${on} disabled=${!t} onClick=${() => { call('kann', { kind: 'val' }); setPicked(i) }} style=${`box-sizing: border-box; height: 82px; padding: 3px; background: none; border: 2px solid ${on ? '#F4F4F4' : 'transparent'}; border-radius: 16px`}>${t ? html`<img key=${t.id} class="popp" alt="" src=${source(t.svg)} style=${`display: block; width: 100%; height: 100%; object-fit: cover; border-radius: 10px; opacity: ${t.old ? 0.25 : 1}; transition: opacity .3s ease`} />` : html`<span style="display: block; width: 100%; height: 100%; border-radius: 10px; background: #161616"></span>`}</button>` })}
</div>
<div style="display: flex; align-items: center; justify-content: space-between">
<div role="group" aria-label="Format" style="display: flex; margin-left: -10px">
${FORMATS.map(([name, , d], i) => html`<button key=${name} aria-pressed=${i === format} onClick=${() => { call('kann', { kind: 'val' }); setFormat(i) }} style=${`height: 44px; min-width: 44px; padding: 0 10px; display: flex; align-items: center; gap: 7px; background: none; border: 0; color: ${i === format ? '#F4F4F4' : '#8C8C8C'}; font-size: 15px; font-weight: 500`}><svg aria-hidden="true" width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.7"><path d=${d} /></svg>${name}</button>`)}
</div>
<button onClick=${redraw} style="height: 44px; padding: 0 0 0 10px; background: none; border: 0; color: #A9B8FF; font-size: 15px; font-weight: 600"><${Swap} text=${now.busy ? 'Ritar' : 'Gör fyra nya'} /></button>
</div>
</main>
${note && html`<p role="status" style="margin: 0 20px 10px; font-size: 14px; line-height: 1.35; color: #A6A6A6; text-align: center">${note}</p>`}
<form class="falt" onSubmit=${e => { e.preventDefault(); redraw() }} style="display: flex; align-items: flex-end; margin: 0 10px 22px; padding: 7px 7px 7px 20px; background: #161616; border: 1px solid #2B2B2B; border-radius: 30px">
<${Grow} label="Beskriv bilden" value=${prompt} high=${44} input=${setPrompt} submit=${redraw} style="flex: 1; min-width: 0; padding: 11px 0" />
<${Act} small at=${now.busy ? 'vantar' : 'skicka'} label=${now.busy ? 'Ritar' : 'Rita bilden'} />
</form>
</div>`
}
