// Allt som sidan inte kan göra själv går genom appen: nätet, minnet, kameran, rösten, mejl och Dynamic Island.
// Nyckeln och serverns adress stannar i appen och kommer aldrig hit.
const native = window.webkit?.messageHandlers?.hugin
const listeners = new Map()

/** Ber appen göra något. Svaret kommer när det är klart. */
export let call = (what, data = {}) => native.postMessage({ what, ...data })
/** Lyssnar på det appen berättar. Ger en funktion som slutar lyssna. */
export function on(what, heard) {
  const all = listeners.get(what) ?? listeners.set(what, new Set()).get(what)
  all.add(heard)
  return () => all.delete(heard)
}
/** Sant om någon lyssnade. Annars sparar appen det tills sidan är redo. */
export const tell = (what, data) => { const all = [...(listeners.get(what) ?? [])]; for (const heard of all) heard(data); return all.length > 0 }
window.hugin = tell

/** I bygget och på utvecklarens dator finns ingen app. Då svarar något annat. */
export const replace = other => { call = other }
export const inApp = !!native

/** Tjänsten sa nej, eller så gick den inte att nå. `lost` betyder att nätet var borta. */
export class Refused extends Error { constructor(message, status) { super(message); this.status = status; this.lost = !status } }
const LOST = 'Jag når inte servern. Kolla att Tailscale är på.'
async function answer(way, path, body) {
  const { status, text } = await call('http', { way, path, ...(body !== undefined && { body: JSON.stringify(body) }) })
  if (!status) throw new Refused(LOST, 0)
  let value = null
  try { value = JSON.parse(text) } catch { }
  if (status >= 400 || value === null) throw new Refused(value?.fel ?? 'Något gick fel på servern.', status)
  return value
}
export const get = path => answer('GET', path)
export const post = (path, body = {}) => answer('POST', path, body)
export const remove = path => answer('DELETE', path)

let nth = 0
/** Ställer en fråga och ger raderna efter hand. */
export async function stream(body, row, signal) {
  const id = 's' + ++nth
  let rest = ''
  const off = on('rader', ({ id: which, text }) => {
    if (which !== id) return
    const lines = (rest + text).split('\n')
    rest = lines.pop()
    for (const line of lines) { let value; try { value = JSON.parse(line) } catch { continue } if (value.sort !== 'liv') row(value) }
  })
  const stop = () => call('sluta', { id })
  signal?.addEventListener('abort', stop, { once: true })
  try {
    const { status, text } = await call('strom', { id, path: 'fragor', body: JSON.stringify(body) })
    if (!status) throw new Refused(LOST, 0)
    if (status >= 400) { let fel; try { fel = JSON.parse(text).fel } catch { } throw new Refused(fel ?? 'Något gick fel på servern.', status) }
  } finally { off(); signal?.removeEventListener('abort', stop) }
}
export const tap = kind => { call('kann', { kind }) }
