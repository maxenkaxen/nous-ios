// Det man väljer med när en bot skapas eller ändras.
import { html } from './preact.js'
import { tap } from './brygga.js'
import { Fagel } from './delar.js'
import { COLORS, NAMES } from './lager.js'

/** Vilken fågel boten är. */
export const Figures = ({ shape, color, pick }) => html`<div role="group" aria-label="Fågel" style="flex: none; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px">${Object.keys(NAMES).map(k => html`<button key=${k} aria-label=${NAMES[k]} aria-pressed=${k === shape} onClick=${() => { tap('val'); pick(k) }} class="ruta-val" style="height: 66px; display: grid; place-items: center; padding: 0; border: 0; border-radius: 18px"><${Fagel} shape=${k} tint=${k === shape ? color : '#8C8C8C'} mood="vila" size=${42} /></button>`)}</div>`

export const Tints = ({ color, pick }) => html`<div role="group" aria-label="Färg" style="flex: none; display: flex; justify-content: space-between">${COLORS.map(([title, value]) => html`<button key=${value} aria-label=${title} aria-pressed=${value === color} onClick=${() => { tap('val'); pick(value) }} class="farg-val" style="box-sizing: border-box; width: 46px; height: 46px; padding: 4px; background: none; border-radius: 23px"><span style=${`display: block; width: 100%; height: 100%; border-radius: 17px; background: ${value}`}></span></button>`)}</div>`

/** En rad med av och på. `sub` förklarar vad det betyder. */
export const Switch = ({ on, set, sub, children }) => html`<button role="switch" aria-checked=${!!on} onClick=${() => { tap('val'); set(!on) }} style="flex: none; width: 100%; min-height: 56px; display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 8px 0; background: none; border: 0; color: #D8D8D8; font-size: 17px; line-height: 1.3; text-align: left"><span style="display: flex; flex-direction: column; gap: 3px"><span>${children}</span>${sub && html`<span style="font-size: 14px; line-height: 1.35; color: #9A9A9A">${sub}</span>`}</span><span class="spak" aria-hidden="true"><span></span></span></button>`

/** Några val bredvid varandra. Den ljusa plattan glider till det som är valt. */
export const Choice = ({ label, items, at, set }) => html`<div role="group" aria-label=${label} class="valrad" style=${`--n: ${items.length}; --at: ${at}`}><span class="platta" aria-hidden="true"></span>${items.map((name, i) => html`<button key=${name} aria-pressed=${i === at} onClick=${() => { if (i !== at) { tap('val'); set(i) } }}>${name}</button>`)}</div>`

/** Det som ligger i minnet, en rad var. Krysset glömmer raden. */
export const Facts = ({ list, forget }) => html`<ul style="flex: none; list-style: none; margin: 0; padding: 0">${list.map(m => html`<li key=${m.id} style="display: flex; align-items: center; gap: 8px; min-height: 48px; border-top: 1px solid #262626"><span style="flex: 1; min-width: 0; padding: 10px 0; font-size: 16px; line-height: 1.4; color: #D8D8D8; overflow-wrap: anywhere">${m.text}</span><button aria-label=${'Glöm: ' + m.text} onClick=${() => forget(m.id)} style="flex: none; width: 44px; height: 44px; margin-right: -12px; display: grid; place-items: center; padding: 0; background: none; border: 0; color: #9A9A9A"><svg aria-hidden="true" width="14" height="14" viewBox="0 0 12 12" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"><path d="M2 2l8 8M10 2l-8 8" /></svg></button></li>`)}</ul>`
