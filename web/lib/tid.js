const two = n => String(n).padStart(2, '0')
export const clock = at => { const d = new Date(at); return two(d.getHours()) + '.' + two(d.getMinutes()) }
const days = (at, now) => { const a = new Date(at), b = new Date(now); a.setHours(0, 0, 0, 0); b.setHours(0, 0, 0, 0); return Math.round((b - a) / 86_400_000) }
/** Rubriken i listan över chattar. */
export const age = (at, now = Date.now()) => { const n = days(at, now); return n <= 0 ? 'I dag' : n === 1 ? 'I går' : n < 7 ? 'Senaste veckan' : 'Tidigare' }
const date = (at, now) => new Date(at).toLocaleDateString('sv-SE', { day: 'numeric', month: 'short', ...(new Date(at).getFullYear() !== new Date(now).getFullYear() && { year: 'numeric' }) }).replace('.', '')
/** "I dag 09.12", "I går 22.15" eller "3 dec 08.00". */
export function when(at, now = Date.now()) { const n = days(at, now); return (n <= 0 ? 'I dag' : n === 1 ? 'I går' : date(at, now)) + ' ' + clock(at) }
/** I listan: klockslaget i dag, annars dagen. */
export function brief(at, now = Date.now()) { const n = days(at, now); return n <= 0 ? clock(at) : n === 1 ? 'I går' : n < 7 ? new Date(at).toLocaleDateString('sv-SE', { weekday: 'long' }).replace(/^./, c => c.toUpperCase()) : date(at, now) }
