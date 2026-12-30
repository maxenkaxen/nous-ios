import { html } from './preact.js'
import { call } from './brygga.js'

// Texten från Claude blir egna delar av sidan, aldrig färdig html. Då kan inget i ett svar köra något här.
const LINK = /^https?:\/\/[^\s]+$/
const open = url => event => { event.preventDefault(); call('oppna', { url }) }

const INLINE = /(`+)([\s\S]+?)\1|\*\*([\s\S]+?)\*\*|__([^_]+?)__|(?<![\w*])\*([^*\n]+?)\*(?![\w*])|(?<![\w_])_([^_\n]+?)_(?![\w_])|~~([^~]+?)~~|\[([^\]\n]+)\]\((https?:\/\/(?:[^\s()]|\([^\s()]*\))+)\)|(https?:\/\/[^\s<>()]+[^\s<>().,:;!?"'”])/g
/** Medan svaret skrivs är varje ord en egen del som tonar in, alltid efter ordet före. `live` minns när orden kom. */
function due(live, n) {
  if (live.late[n] !== undefined) return live.late[n]
  const now = performance.now(), before = live.at ?? 0
  live.at = Math.max(now, before + (before - now > 300 ? 5 : 20))
  return live.late[n] = Math.round(live.at - now)
}
function words(text, live) {
  if (!live) return [text]
  return text.split(/(\s+)/).filter(Boolean).map(w => /^\s/.test(w) ? w : html`<span class="ord" style=${`animation-delay: ${due(live, live.count)}ms`}>${(live.count++, w)}</span>`)
}
export function inline(text, live) {
  const out = []
  let at = 0
  for (const m of text.matchAll(INLINE)) {
    if (m.index > at) out.push(...words(text.slice(at, m.index), live))
    const [all, , code, bold, bold2, em, em2, gone, name, url, bare] = m
    if (code !== undefined) out.push(html`<code>${code.trim()}</code>`)
    else if (bold ?? bold2) out.push(html`<strong>${inline(bold ?? bold2, live)}</strong>`)
    else if (em ?? em2) out.push(html`<em>${inline(em ?? em2, live)}</em>`)
    else if (gone) out.push(html`<s>${inline(gone, live)}</s>`)
    else if (url && LINK.test(url)) out.push(html`<a href=${url} onClick=${open(url)}>${inline(name, live)}</a>`)
    else if (bare) out.push(html`<a href=${bare} onClick=${open(bare)}>${bare.replace(/^https?:\/\/(www\.)?/, '').slice(0, 40)}</a>`)
    else out.push(...words(all, live))
    at = m.index + all.length
  }
  if (at < text.length) out.push(...words(text.slice(at), live))
  return out
}
const lines = (text, live) => text.split('\n').flatMap((line, i) => i ? [html`<br />`, ...inline(line, live)] : inline(line, live))

const ITEM = /^(\s*)(?:([-*•])|(\d{1,3})[.)])\s+(.*)$/, FENCE = /^\s*(```+|~~~+)\s*([\w+#.-]*)\s*$/, ROW = /^\s*\|.*\|\s*$/
const cells = line => line.trim().replace(/^\||\|$/g, '').split(/(?<!\\)\|/).map(c => c.trim().replace(/\\\|/g, '|'))

/** Delar upp texten i stycken, listor, kod, tabeller och rubriker. */
export function blocks(text) {
  const out = [], rows = text.replace(/\r/g, '').split('\n')
  let i = 0
  while (i < rows.length) {
    const row = rows[i]
    if (!row.trim()) { i++; continue }
    const fence = FENCE.exec(row)
    if (fence) {
      const code = []
      i++
      while (i < rows.length && !rows[i].trim().startsWith(fence[1])) code.push(rows[i++])
      i++
      out.push({ kind: 'kod', text: code.join('\n') })
      continue
    }
    const head = /^#{1,6}\s+(.*?)\s*#*$/.exec(row)
    if (head) { out.push({ kind: 'rubrik', text: head[1] }); i++; continue }
    if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(row)) { out.push({ kind: 'linje' }); i++; continue }
    if (ROW.test(row) && /^\s*\|?[\s:|-]*-[\s:|-]*\|?\s*$/.test(rows[i + 1] ?? '') && rows[i + 1].includes('|')) {
      const table = { kind: 'tabell', head: cells(row), rows: [] }
      i += 2
      while (i < rows.length && ROW.test(rows[i])) table.rows.push(cells(rows[i++]))
      out.push(table)
      continue
    }
    if (/^\s*>/.test(row)) {
      const quote = []
      while (i < rows.length && /^\s*>/.test(rows[i])) quote.push(rows[i++].replace(/^\s*>\s?/, ''))
      out.push({ kind: 'citat', text: quote.join('\n') })
      continue
    }
    if (ITEM.test(row)) {
      const list = { kind: 'lista', numbered: !!ITEM.exec(row)[3], start: Number(ITEM.exec(row)[3] ?? 1), items: [] }
      while (i < rows.length) {
        const item = ITEM.exec(rows[i])
        if (item && !item[1] !== !!list.items.length && item[1].length < 2 && !!item[3] !== list.numbered) break
        if (item) list.items.push({ text: item[4], deep: item[1].length >= 2 && list.items.length > 0 })
        else if (rows[i].trim() && /^\s/.test(rows[i]) && list.items.length) list.items.at(-1).text += '\n' + rows[i].trim()
        else if (!rows[i].trim() && ITEM.test(rows[i + 1] ?? '')) { i++; continue }
        else break
        i++
      }
      out.push(list)
      continue
    }
    const words = []
    while (i < rows.length && rows[i].trim() && !FENCE.test(rows[i]) && !/^#{1,6}\s/.test(rows[i]) && !(words.length && ITEM.test(rows[i]) && !/^\s*\d/.test(rows[i]))) words.push(rows[i++].trim())
    out.push({ kind: 'stycke', text: words.join('\n') })
  }
  return out
}

function draw(b, live) {
  if (b.kind === 'kod') return html`<pre class=${live ? 'ny' : ''}><code>${b.text}</code></pre>`
  if (b.kind === 'rubrik') return html`<h3>${inline(b.text, live)}</h3>`
  if (b.kind === 'linje') return html`<hr />`
  if (b.kind === 'citat') return html`<blockquote>${lines(b.text, live)}</blockquote>`
  if (b.kind === 'tabell') return html`<div class="tabell"><table><thead><tr>${b.head.map(c => html`<th>${inline(c, live)}</th>`)}</tr></thead><tbody>${b.rows.map(r => html`<tr>${r.map(c => html`<td>${inline(c, live)}</td>`)}</tr>`)}</tbody></table></div>`
  if (b.kind === 'lista') {
    const items = b.items.map(it => html`<li style=${it.deep ? 'margin-left: 1em' : ''}>${lines(it.text, live)}</li>`)
    return b.numbered ? html`<ol start=${b.start}>${items}</ol>` : html`<ul>${items}</ul>`
  }
  return html`<p>${lines(b.text, live)}</p>`
}
/** Det som inte är färdigskrivet ska inte synas som stjärnor och klamrar. */
export function tidy(text) {
  const cut = text.lastIndexOf('\n') + 1, whole = text.slice(0, cut)
  let line = text.slice(cut).replace(/\[([^\]\n]*)\]\([^)\s]*$/, '$1')
  for (const mark of ['**', '`']) if (line.split(mark).length % 2 === 0) line = line.endsWith(mark) ? line.slice(0, -mark.length) : line + mark
  return whole + line
}
/** Löptext utan bubbla, som i den vanliga chatten. */
export function Text({ text, gap = 12, live }) {
  if (live) live.count = 0
  return html`<div class="text" style=${`display: flex; flex-direction: column; gap: ${gap}px`}>${blocks(text).map(b => draw(b, live))}</div>`
}
/** Styckena i ett botsvar, ett per bubbla. Blir det många samlas resten i den sista. */
export function bubbles(text, most = 4) {
  const all = []
  // En rubrik hör ihop med det som kommer efter, och så gör en mening som slutar med kolon.
  for (const b of blocks(text)) { const last = all.at(-1); if (last && (last.at(-1).kind === 'rubrik' || (b.kind !== 'stycke' && last.at(-1).text?.endsWith(':')))) last.push(b); else all.push([b]) }
  return all.length > most ? [...all.slice(0, most - 1), all.slice(most - 1).flat()] : all
}
export const Bubble = ({ parts }) => html`<div class="text" style="display: flex; flex-direction: column; gap: 10px">${parts.map(b => draw(b))}</div>`

/** Meningarna som är färdiga att säga. `over` betyder att inget mer kommer. */
export function sentences(text, over = true) {
  const all = spoken(text).split(/(?<=[.!?…][”"')]*)\s+(?=[\p{Lu}\d”"'(–-])|\n+/u).map(t => t.trim()).filter(Boolean)
  return over ? all : all.slice(0, -1)
}
/** Så som rösten säger det. */
export const spoken = text => blocks(text).map(b => b.kind === 'kod' ? 'Koden ser du i chatten.' : b.kind === 'tabell' ? 'Tabellen ser du i chatten.' : b.kind === 'lista' ? b.items.map(i => i.text).join('. ') : b.text ?? '')
  .join('\n').replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/https?:\/\/\S+/g, 'en länk').replace(/[*_`#>|~]/g, '').trim()
