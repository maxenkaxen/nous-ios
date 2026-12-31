// Sökningen i menyn. Det som finns i telefonen visas direkt, även utan nät, och serverns träffar läggs till när de kommer.
import { html } from './preact.js'

const fold = text => String(text ?? '').toLocaleLowerCase('sv')
export const words = q => [...new Set(fold(q).split(/\s+/).filter(Boolean))].slice(0, 6)
const all = (need, text) => { const low = fold(text); return need.every(w => low.includes(w)) }
/** Texten utan rubriktecken, stjärnor och länkadresser, på en rad. */
const bare = text => text.replace(/\[([^\]]*)\]\([^)\s]*\)/g, '$1').replace(/[*`#|>]+|__+/g, '').replace(/\s+/g, ' ').trim()
function bit(text, need) {
  const flat = bare(text), low = fold(flat), hit = Math.min(...need.map(w => low.indexOf(w)).filter(i => i >= 0)), from = Number.isFinite(hit) ? Math.max(0, hit - 24) : 0
  const gap = flat.indexOf(' ', from), at = !from ? 0 : gap >= 0 && gap < hit ? gap + 1 : from
  return (at ? '…' : '') + Array.from(flat.slice(at, at + 220)).slice(0, 110).join('')
}

/** Alla träffar, namnen först och sedan det senaste. `far` är serverns: { id, message, at, snippet }. */
export function find(need, { chats, bots, groups }, threads, far = []) {
  const places = [...chats.map(c => ({ id: c.id, title: c.title, at: c.updated })), ...groups.map(g => ({ id: g.id, title: g.name, at: g.at, group: g })), ...bots.map(b => ({ id: b.id, title: b.name, at: b.at, bot: b }))]
  return places.flatMap(p => {
    const named = all(need, p.title), near = threads[p.id]?.findLast(m => ['du', 'nous', 'ge'].includes(m.role) && m.text && all(need, m.text)), there = far.find(h => h.id === p.id)
    if (!named && !near && !there) return []
    // Servern kan ha något nyare än det som är sparat här.
    const own = near && !(there && there.at > near.at)
    return [{ ...p, named, message: own ? near.id : there?.message, text: own ? bit(near.text, need) : there?.snippet, at: (own ? near.at : there?.at) ?? p.at ?? 0 }]
  }).sort((a, b) => b.named - a.named || b.at - a.at)
}

const quote = w => w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
/** Texten med det man sökte på i ljusare färg. */
export const Marked = ({ text, need }) => text.split(new RegExp(`(${[...need].sort((a, b) => b.length - a.length).map(quote).join('|')})`, 'giu')).map((part, i) => i % 2 ? html`<mark>${part}</mark>` : part)
