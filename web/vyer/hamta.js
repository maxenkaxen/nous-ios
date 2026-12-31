// Hämtar det en annan AI minns om användaren. Den andra appen skriver ut det, och texten klistras in här.
import { html, useEffect, useRef, useState } from '../lib/preact.js'
import { call, post, remove as erase, tap } from '../lib/brygga.js'
import { Back, PAGE, top } from '../lib/delar.js'
import { back } from '../lib/lager.js'
import { Choice, Facts } from '../lib/val.js'

const FROM = [['Claude', 'https://claude.ai/new'], ['Gemini', 'https://gemini.google.com/app']]
const ASK = `Skriv ut allt du minns om mig, både dina sparade minnen och det du har lärt dig i våra chattar. Jag ska flytta det till en annan app.

En sak per rad. Använd mina egna ord när du kan, och skriv datumet först om du vet när du fick veta det. Korta inte ner, slå inte ihop och gissa inte.

Ta med:
- hur jag vill att du svarar
- vem jag är, var jag bor och vilka som finns omkring mig
- jobb, studier och intressen
- vad jag tycker om och inte tål
- projekt, planer och viktiga datum

Utelämna lösenord, koder och kortnummer. Lägg allt i ett enda kodblock så att jag kan kopiera det, och säg till om något inte fick plats.`
const Step = ({ nr, children }) => html`<h2 style="flex: none; display: flex; align-items: center; gap: 10px; margin: 30px 0 10px; font-size: 17px; line-height: 1.3; font-weight: 600"><span aria-hidden="true" style="flex: none; width: 24px; height: 24px; display: grid; place-items: center; border-radius: 12px; background: #262626; font-size: 14px">${nr}</span><span>${children}</span></h2>`
const Hint = ({ children }) => html`<p style="flex: none; margin: 0 0 14px; font-size: 15px; line-height: 1.4; color: #A6A6A6">${children}</p>`
const wide = 'flex: none; width: 100%; height: 54px; display: grid; place-items: center; border: 0; border-radius: 27px; font-size: 17px; font-weight: 600; '

export function Hamta() {
  const [from, setFrom] = useState(0), [text, setText] = useState(''), [copied, setCopied] = useState(false), [at, setAt] = useState('ny'), [facts, setFacts] = useState([]), [full, setFull] = useState(false), [fault, setFault] = useState('')
  const there = useRef(true), pane = useRef(), [name, url] = FROM[from]
  useEffect(() => () => { there.current = false }, [])
  const failed = error => { if (there.current) { setFault(error.message); setAt(now => now === 'laser' ? 'ny' : now) } }
  const copy = async () => { tap('latt'); setFault(''); await call('kopiera', { text: ASK }); setCopied(true); setTimeout(() => call('oppnaapp', { url }), 350) }
  const move = async () => {
    document.activeElement?.blur(); setFault(''); setAt('laser')
    try {
      const { added, full } = await post('minnen', { text })
      if (!there.current) return
      call('kann', { kind: 'klar' }); setFacts(added); setFull(full); setAt('klar'); pane.current?.scrollTo({ top: 0 })
    } catch (error) { failed(error) }
  }
  const forget = id => { tap('val'); const had = facts; setFacts(facts.filter(m => m.id !== id)); erase('minnen/' + id).catch(error => { setFacts(had); failed(error) }) }
  const undo = () => { tap('val'); post('minnen/glom', { ids: facts.map(m => m.id) }).then(() => { if (there.current) { setFacts([]); setAt('ny') } }, failed) }
  return html`<div class="skarm" style=${PAGE}>
<header style=${`position: relative; z-index: 1; background: #000; display: flex; align-items: center; justify-content: space-between; padding: ${top(40)} 12px 0`}><button aria-label="Tillbaka" onClick=${back} style="width: 44px; height: 44px; display: grid; place-items: center; background: none; border: 0; color: #F4F4F4; padding: 0"><${Back} /></button><h1 style="margin: 0; font-size: 17px; font-weight: 600">Hämta minnen</h1><span style="width: 44px"></span></header>
<main ref=${pane} onClick=${e => { if (!e.target.closest('button, textarea')) document.activeElement?.blur() }} style="flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column; padding: 14px 20px 24px">
${at === 'klar' ? html`<div class="ny" key="klar" style="display: flex; flex-direction: column"><h2 style="margin: 10px 0 6px; font-size: 28px; line-height: 1.2; font-weight: 500; letter-spacing: -0.02em">${facts.length ? facts.length === 1 ? 'Ett nytt minne' : facts.length + ' nya minnen' : 'Inget nytt'}</h2>
<${Hint}>${full ? 'Nu är minnet fullt, så allt fick inte plats. Ta bort något du inte behöver och hämta igen.' : facts.length ? 'Stryk det som inte stämmer. Resten använder Hugin i alla chattar.' : 'Hugin visste redan det som stod där, eller så fanns det inget att ta med.'}<//>
<${Facts} list=${facts} forget=${forget} /></div>`
  : html`<div key="ny" style="display: flex; flex-direction: column"><${Choice} label="Var minnena finns" items=${FROM.map(f => f[0])} at=${from} set=${i => { setFrom(i); setCopied(false) }} />
<${Step} nr="1">Be ${name} skriva ut allt<//>
<${Hint}>Knappen kopierar frågan och öppnar ${name}. Klistra in den i en ny chatt, skicka och kopiera svaret.<//>
<button onClick=${copy} style=${wide + 'background: #262626; color: #F4F4F4'}>${copied ? 'Kopierat, öppna ' + name + ' igen' : 'Kopiera och öppna ' + name}</button>
<${Step} nr="2">Klistra in svaret här<//>
<textarea aria-label=${'Svaret från ' + name} rows="7" value=${text} disabled=${at === 'laser'} autocomplete="off" autocorrect="off" spellcheck="false" placeholder="Håll fingret här och välj Klistra in" onInput=${e => { setText(e.target.value); setFault('') }} class="jobbet" style="overflow-y: auto"></textarea></div>`}
${fault && html`<p role="alert" class="ny" style="flex: none; margin: 14px 0 0; font-size: 15px; line-height: 1.35; color: #FF7A66">${fault}</p>`}
</main>
<div class="bas" style="display: flex; flex-direction: column; gap: 8px; padding: 0 20px var(--botten-kant, 24px)">${at === 'klar' ? html`${facts.length > 1 && html`<button onClick=${undo} style=${wide + 'background: none; color: #A6A6A6'}>Ångra alla</button>`}<button onClick=${back} style=${wide + 'background: #F4F4F4; color: #000'}>Klart</button>`
  : at === 'laser' ? html`<p role="status" style=${wide + 'margin: 0; color: #A6A6A6; font-weight: 400'}>Hugin läser</p>`
  : html`<button onClick=${move} disabled=${!text.trim()} style=${wide + (text.trim() ? 'background: #F4F4F4; color: #000' : 'background: #161616; color: #7A7A7A')}>Hämta minnena</button>`}</div>
</div>`
}
