// Håll inne ett meddelande för att få fler val: en emoji på det en bot har skrivit, kopiera, eller ändra det man själv frågade.
import { html, useRef, useState } from './preact.js'
import { call, tap } from './brygga.js'

export const EMOJIS = ['👍', '❤️', '😂', '🎉', '🤔', '👎']
const NAMES = ['Tummen upp', 'Hjärta', 'Skratt', 'Fira', 'Fundersam', 'Tummen ner']

/** Emojierna som sitter på en bubbla. */
export const Smiles = ({ m, side = 'hoger' }) => m.react?.length ? html`<span key=${m.react.map(r => r.e).join('')} class=${`smajl ${side}${m.popped && Date.now() - m.popped < 900 ? ' ny-smajl' : ''}`} aria-label=${m.react.map(r => (r.by ? 'Boten' : 'Du') + ' reagerade med ' + r.e).join(', ')}>${[...new Set(m.react.map(r => r.e))].join('')}</span>` : null

/** Bubblan man håller på lyfts upp, och valen kommer ur den. `at` är { m, box, copy }. Utan `pick` finns inga emojier, och med `edit` går frågan att ändra. */
export function Palette({ at, gone, close, pick, edit }) {
  // Fingret som höll inne bubblan ligger kvar. När det lyfts ska inget av det här tryckas på.
  const own = useRef(false), [done, setDone] = useState(false), { m, box, copy } = at, wide = 306, mine = m.react?.find(r => !r.by)?.e
  const x = Math.max(12, Math.min(box.left, innerWidth - wide - 12)), up = Math.max(64, Math.min(box.top - 66, innerHeight - 240)), down = Math.max((pick ? up : 0) + 70, Math.min(box.bottom + 10, innerHeight - 110)), side = m.role === 'du' ? `right: ${Math.max(12, innerWidth - box.right)}px` : `left: ${box.left}px`
  const stop = e => e.stopPropagation()
  return html`<div class=${'palett' + (gone ? ' ut' : '')} inert=${gone} onPointerDown=${() => { own.current = true }} onClickCapture=${e => { if (!own.current) e.stopPropagation() }} onTouchStart=${stop} onTouchMove=${e => { stop(e); if (e.cancelable) e.preventDefault() }}>
<button class="slapp slojan" aria-label="Stäng" onClick=${close}></button>
<div class="lyft-bubbla" aria-hidden="true" ref=${el => { if (el && !el.firstChild) el.append(copy) }} style=${`left: ${box.left}px; top: ${box.top}px; width: ${box.width}px; height: ${box.height}px`}></div>
${pick && html`<div role="group" aria-label="Reagera" class="emojier" style=${`left: ${x}px; top: ${up}px; width: ${wide}px`}>${EMOJIS.map((e, i) => html`<button key=${e} aria-label=${NAMES[i]} aria-pressed=${e === mine} style=${`animation-delay: ${.03 + i * .028}s`} onClick=${() => { tap('latt'); pick(m, e); close() }}>${e}</button>`)}</div>`}
<div class=${'valen' + (m.role === 'du' ? ' mina' : '')} style=${`${side}; top: ${down}px`}>${edit && html`<button onClick=${() => { tap('latt'); edit(m); close() }}>Ändra</button>`}${m.text && html`<button onClick=${() => { call('kopiera', { text: m.text }); tap('latt'); setDone(true); setTimeout(close, 520) }}>${done ? 'Kopierat' : 'Kopiera'}</button>`}</div>
</div>`
}

/** Det som ska lyftas: var bubblan är, och en bild av den. */
export function lifted(m, el) {
  const box = el.getBoundingClientRect(), copy = el.cloneNode(true)
  copy.classList.remove('fran-bot', 'fran-mig'); copy.querySelector('.smajl')?.remove()
  copy.style.maxWidth = 'none'; copy.style.width = '100%'; copy.style.margin = '0'
  return { m, box, copy }
}
