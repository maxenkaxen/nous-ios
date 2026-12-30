import { html, useEffect, useRef, useState } from '../lib/preact.js'
import { call, post } from '../lib/brygga.js'
import { Back, Fagel, PAGE, top } from '../lib/delar.js'
import { COLORS, NAMES, back, home, refresh, s, uuid } from '../lib/lager.js'

const JOB = 'Väck mig klockan 7 med tre nyheter jag inte får missa.'
export function NyBot() {
  const [shape, setShape] = useState('larka'), [color, setColor] = useState(2), [name, setName] = useState('Lärkan'), [ask, setAsk] = useState(true), [job, setJob] = useState(JOB)
  const [at, setAt] = useState('ny'), [typing, setTyping] = useState(false), [fault, setFault] = useState(''), timer = useRef(), id = useRef(uuid()), touched = useRef(false), there = useRef(true)
  useEffect(() => () => { there.current = false; clearTimeout(timer.current) }, [])
  const c = COLORS[color][1], own = !Object.values(NAMES).includes(name), shown = name.trim() || 'boten'
  const pick = fn => () => { call('kann', { kind: 'val' }); setFault(''); if (at === 'klar') { id.current = uuid(); setAt('ny') } fn() }
  const create = async () => {
    document.activeElement?.blur(); clearTimeout(timer.current); setTyping(false); setFault(''); setAt('vaknar')
    const from = Date.now()
    try {
      await post('bottar/' + id.current, { name: name.trim() || NAMES[shape], figure: shape, color: c, careful: ask, job: job.trim() || JOB })
      await new Promise(done => setTimeout(done, Math.max(0, 2000 - (Date.now() - from))))
      refresh(); call('kann', { kind: 'klar' })
      if (there.current) setAt('klar')
    } catch (error) { if (there.current) { setAt('ny'); setFault(error.message) } }
  }
  return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; background: #000; display: flex; align-items: center; justify-content: space-between; padding: ${top(40)} 12px 0`}><button aria-label="Tillbaka till flocken" onClick=${back} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Back} /></button><h1 style="margin: 0; font-size: 17px; font-weight: 600">Ny bot</h1><span style="width: 44px"></span></header>
<main onClick=${e => { if (!e.target.closest('button, input, textarea, label')) document.activeElement?.blur() }} style="flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column; padding: 0 20px">
<div style="display: flex; flex: none; justify-content: center; padding-top: 6px; border-bottom: 2px solid #F4F4F4"><${Fagel} shape=${shape} tint=${c} mood=${at === 'klar' ? 'klar' : at === 'vaknar' ? 'startar' : typing ? 'lyssnar' : 'vila'} size=${148} /></div>
<input aria-label="Namn på boten" value=${name} maxlength="14" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="done" onKeyDown=${e => { if (e.key === 'Enter') e.currentTarget.blur() }} onInput=${e => { clearTimeout(timer.current); timer.current = setTimeout(() => setTyping(false), 1200); setTyping(true); setFault(''); setName(e.target.value); if (at === 'klar') { id.current = uuid(); setAt('ny') } }} style="flex: none; width: 100%; height: 60px; box-sizing: border-box; margin-top: 6px; padding: 0; background: none; border: 0; outline: 0; color: #F4F4F4; font-size: 34px; font-weight: 500; letter-spacing: -0.02em; text-align: center" />
<div role="group" aria-label="Fågel" style="flex: none; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; margin-top: 8px">${Object.keys(NAMES).map(k => html`<button key=${k} aria-label=${NAMES[k]} aria-pressed=${k === shape} onClick=${pick(() => { setShape(k); if (!own) setName(NAMES[k]) })} style=${`height: 66px; display: grid; place-items: center; padding: 0; background: ${k === shape ? '#262626' : 'transparent'}; border: 0; border-radius: 18px`}><${Fagel} shape=${k} tint=${k === shape ? c : '#8C8C8C'} mood="vila" size=${42} /></button>`)}</div>
<div role="group" aria-label="Färg" style="flex: none; display: flex; justify-content: space-between; margin: 14px 0 0">${COLORS.map(([title, value], i) => html`<button key=${value} aria-label=${title} aria-pressed=${i === color} onClick=${pick(() => setColor(i))} style=${`box-sizing: border-box; width: 46px; height: 46px; padding: 4px; background: none; border: 2px solid ${i === color ? '#F4F4F4' : 'transparent'}; border-radius: 23px`}><span style=${`display: block; width: 100%; height: 100%; border-radius: 17px; background: ${value}`}></span></button>`)}</div>
<label for="jobb" style="flex: none; margin: 18px 0 8px; font-size: 17px; font-weight: 600">Vad ska den göra?</label>
<textarea id="jobb" rows="2" value=${job} onFocus=${e => { if (!touched.current) { touched.current = true; const el = e.currentTarget; requestAnimationFrame(() => el.select()) } }} onInput=${e => { setJob(e.target.value); setFault('') }} style="flex: none; box-sizing: border-box; width: 100%; padding: 13px 16px; background: #161616; border: 1px solid #2B2B2B; border-radius: 18px; color: #F4F4F4; font-size: 17px; line-height: 1.4; resize: none"></textarea>
<button role="switch" aria-checked=${ask} onClick=${() => { call('kann', { kind: 'val' }); setAsk(!ask) }} style="flex: none; width: 100%; min-height: 56px; display: flex; align-items: center; justify-content: space-between; margin-top: 6px; padding: 0; background: none; border: 0; color: #D8D8D8; font-size: 17px; text-align: left">Fråga mig innan den skickar något<span aria-hidden="true" style=${`flex: none; width: 50px; height: 30px; box-sizing: border-box; padding: 3px; border-radius: 15px; background: ${ask ? '#A9B8FF' : '#333333'}`}><span style=${`display: block; width: 24px; height: 24px; border-radius: 12px; background: ${ask ? '#000' : '#B4B4B4'}; transform: ${ask ? 'translateX(20px)' : 'none'}; transition: transform .2s`}></span></span></button>
${fault && html`<p role="alert" style="margin: 4px 0 12px; font-size: 15px; line-height: 1.35; color: #A6A6A6">${fault}</p>`}
</main>
<div class="bas" style="padding: 0 20px var(--botten-kant, 24px)">${at === 'ny' ? html`<button onClick=${create} style="width: 100%; height: 54px; border: 0; border-radius: 27px; background: #F4F4F4; color: #000; font-size: 17px; font-weight: 600">Skapa ${shown}</button>`
  : at === 'vaknar' ? html`<p role="status" style="height: 54px; margin: 0; display: grid; place-items: center; font-size: 17px; color: #A6A6A6">${shown} vaknar</p>`
  : html`<button onClick=${() => home('flock')} style="width: 100%; height: 54px; display: grid; place-items: center; border: 0; border-radius: 27px; background: #262626; color: #F4F4F4; font-size: 17px; font-weight: 600">${shown} är redo. Till flocken</button>`}</div>
</div>`
}
