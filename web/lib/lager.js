import { call, get, on, post, remove as erase, stream } from './brygga.js'
import { wantsPlace } from './plats.js'
import { pace } from './rorelse.js'
import { art } from './motiv.js'

/** Telefonens tidszon, så att bottarna sover och jobbar på rätt tider även på resa. */
const zone = () => new Intl.DateTimeFormat().resolvedOptions().timeZone ?? ''
/** Lägena innan servern har svarat första gången. Sedan gäller serverns egna, som också säger vilken modell som svarar. */
const MODES = [{ id: 'snabb', name: 'Snabb', about: 'Svarar direkt', doing: 'Tänker' }, { id: 'djup', name: 'Djup', about: 'Tänker längre och läser på', doing: 'Tänker igenom det' }, { id: 'bolla', name: 'Bolla', about: 'Kastar idéer fram och tillbaka', doing: 'Vänder på det' }]
export const modes = () => s.flock.modes?.length ? s.flock.modes : MODES
export const modeNow = () => modes().find(m => m.id === s.mode) ?? modes()[0]
export const NAMES = { korp: 'Korpen', duva: 'Duvan', gok: 'Göken', hackspett: 'Hackspetten', uggla: 'Ugglan', skata: 'Skatan', larka: 'Lärkan', stork: 'Storken' }
export const COLORS = [['Vit', '#F4F4F4'], ['Blå', '#A9B8FF'], ['Gul', '#FFC65C'], ['Röd', '#FF7A66'], ['Lila', '#C9A6FF'], ['Grön', '#7FE0B4']]
const EMPTY = { chats: [], bots: [], groups: [], waiting: [], open: [], dator: null }

/** Allt som skärmarna visar. */
export const s = {
  ready: false, paired: false, lost: false, active: true, trouble: '',
  view: [{ name: 'chatt' }], way: '',
  flock: EMPTY, threads: {}, runs: {}, queue: {}, drafts: {}, bags: {}, glad: null,
  chat: null, mode: 'snabb', voice: 0,
  /** Hur många sekunder varje svar tog att börja på, och vilken fråga som just har ställts i en chatt. */
  took: {}, asked: {}, same: {},
  /** Frågan som håller på att ändras i en chatt, och meddelandet man just har sökt fram: { chat, id }. */
  edits: {}, find: null
}
const heard = new Set()
let told = false
export const listen = fn => { heard.add(fn); return () => heard.delete(fn) }
/** Ritar om, en gång per varv hur mycket som än har ändrats. */
export function changed() {
  if (told) return
  told = true
  queueMicrotask(() => { told = false; for (const fn of [...heard]) fn() })
}
const wait = ms => new Promise(done => setTimeout(done, ms))
export const uuid = () => crypto.randomUUID?.() ?? 'x' + Date.now().toString(36) + Math.random().toString(36).slice(2, 10)

// Var man är
export const here = () => s.view.at(-1)
let views = 0
export function go(name, more = {}) {
  s.view = [...s.view, { name, ...more, nr: ++views }]; s.way = 'fram'; s.trouble = ''
  if (name === 'bot') open(more.chat)
  changed()
}
export function back() { if (s.view.length > 1) { s.view = s.view.slice(0, -1); s.way = 'bak'; s.trouble = ''; refresh(); changed() } }
/** Går till en skärm som redan finns bakom, annars till en ny. */
export function home(name, more = {}) {
  const at = s.view.findLastIndex(v => v.name === name && v.chat === more.chat)
  if (at >= 0) { s.view = s.view.slice(0, at + 1); s.way = 'bak'; refresh(); changed() } else go(name, more)
}
export function openMain(chat) { s.chat = chat; delete s.asked[chat]; if (s.view.length > 1) s.way = 'bak'; s.view = s.view.slice(0, 1); if (chat) open(chat); changed() }
export const newChat = () => { s.chat = null; s.drafts.ny = ''; changed() }
/** En genväg rakt in: en ny fråga med tangentbordet uppe, samtalet eller bottarna. Det man höll på att skriva ligger kvar. */
export function visit(to) {
  if (!s.paired) return
  s.chat = null; s.view = s.view.slice(0, 1); s.way = ''; s.trouble = ''; s.visits = (s.visits ?? 0) + 1; s.write = to === 'ny'
  if (to === 'prata') go('rost'); else if (to === 'bottar') go('flock'); else changed()
}

export const botOf = id => s.flock.bots.find(b => b.id === id)
export const groupOf = id => s.flock.groups.find(g => g.id === id)
/** Hugin finns alltid, även innan servern har svarat. */
export const look = id => { const b = botOf(id); return { id, name: b?.name ?? 'Hugin', shape: b?.figure ?? 'korp', c: b?.color ?? '#F4F4F4' } }

/** Botens fönster i flockens dator, om det är öppet. */
export const screenOf = id => { const pc = s.flock.dator; return pc && [pc, ...(pc.others ?? [])].find(w => w.bot === id && w.state !== 'klar') }

/** Är chatten framme på skärmen just nu? */
const watching = chat => s.active && (here().name === 'bot' ? here().chat === chat : here().name === 'chatt' && s.chat === chat)

// Hur fåglarna mår
export function moodOf(id) {
  for (const run of Object.values(s.runs)) if (run.by === id && !run.main) return run.typing ? 'vila' : Date.now() - run.since > 12_000 ? 'jobbar' : 'letar'
  if (s.glad === id) return 'klar'
  return { väntar: 'fragar', behöver: 'fragar', jobbar: 'jobbar', nytt: 'notis', sover: 'sover' }[botOf(id)?.state] ?? 'vila'
}
/** I chattens huvud lyssnar fågeln medan man skriver till den. */
export const perch = (id, draft) => { const mood = moodOf(id); return draft.trim() && ['vila', 'sover', 'fragar', 'notis'].includes(mood) ? 'lyssnar' : mood }

// Servern
let asking = null, timer
export function refresh() {
  asking ??= (async () => {
    try {
      const told = pace.hz && !pace.told, flock = await get('laget?zon=' + encodeURIComponent(zone()) + (told ? '&takt=' + pace.hz : ''))
      if (told) pace.told = true
      s.flock = { ...EMPTY, ...flock }; s.lost = false; s.paired = true
      for (const { id, chat, by } of s.flock.open) if (!s.runs[chat] && watching(chat)) join(chat, id, by)
      // Hörde boten av sig själv och hann bli klar emellan står svaret bara på servern.
      const { chat } = here()
      if (chat && !s.runs[chat] && (botOf(chat) ?? groupOf(chat))?.unread) open(chat)
      // Svar som blev klara medan appen var stängd ska inte stå kvar i Dynamic Island.
      call('pagar', { chats: [...new Set([...s.flock.open.map(o => o.chat), ...Object.keys(s.runs)])] })
      keep()
    } catch (error) { if (error.status === 401) s.paired = false; else s.lost = true }
    asking = null
    changed()
    if (!s.lost) resend()
    clearTimeout(timer)
    if (s.active) timer = setTimeout(refresh, s.lost ? 5000 : s.flock.open.length ? 3000 : 20_000)
  })()
  return asking
}
/** Det som redan syns ska inte börja om för att listan hämtas igen. */
const same = (rows, old = []) => rows.map(row => { const { fresh, shown, popped } = old.find(m => m.id === row.id) ?? {}; return { ...row, ...(fresh && { fresh }), ...(shown && { shown }), ...(popped && { popped }) } })
/** Hämtar en chatt. Det som är sparat visas så länge. */
export async function open(chat) {
  refresh()
  // Pågår ett svar som någon annan startade saknas frågan här, så då hämtas listan ändå.
  const free = () => !s.runs[chat] || s.runs[chat].joined
  if (free()) try {
    const rows = await get('chattar/' + chat)
    // Något kan ha skickats medan listan hämtades.
    if (free()) s.threads[chat] = [...same(rows, s.threads[chat]), ...(s.threads[chat] ?? []).filter(m => m.failed && !rows.some(r => r.id === m.id))]
    s.lost = false
    keep()
  } catch (error) { if (error.lost) s.lost = true; s.threads[chat] ??= [] }
  if (watching(chat)) read(chat)
  // Det man sökte fram kan ha försvunnit.
  if (s.find?.chat === chat && !s.threads[chat].some(m => m.id === s.find.id)) s.find = null
  changed()
}
const read = chat => { const b = botOf(chat) ?? groupOf(chat); if (b) b.unread = false; if (b?.state === 'nytt') b.state = 'vaken'; post('last/' + chat).catch(() => {}) }

/** Skickar ett meddelande. En bot som jobbar svarar direkt ändå. I de andra chattarna väntar det på sin tur. */
export function send(chat, text, more = {}) {
  const main = !botOf(chat) && !groupOf(chat), { photos = [], files = [], talk = false } = more
  const message = { id: uuid(), role: 'du', text, at: Date.now(), fresh: Date.now(), ...(photos.length && { photos: photos.map(p => p.id), shown: Object.fromEntries(photos.map(p => [p.id, p.data])) }), ...(files.length && { files: files.map(f => f.name) }) }
  s.threads[chat] = [...(s.threads[chat] ?? []), message]
  s.drafts[chat] = ''; s.bags[chat] = []; s.trouble = ''; s.find = null; delete s.edits[chat]
  if (main) s.asked[chat] = message.id
  const body = { id: message.id, chat, text, mode: main ? modeNow().id : 'bot', tell: true, talk, photos: photos.map(({ id, data }) => ({ id, data })), files }
  if (between(chat, body)) aside(chat, body)
  else if (s.runs[chat]) { (s.queue[chat] ??= []).push(body); changed() }
  else start(chat, body, main)
  return message.id
}
/** Går det att säga till boten medan den jobbar? Bilder, filer och röst får ett eget svar efteråt. */
const between = (chat, body) => !!s.runs[chat] && !s.runs[chat].halted && !!botOf(chat) && !!body.text.trim() && !body.photos.length && !body.files.length && !body.talk
/** Säger något till en bot mitt i jobbet. Den svarar kort, och det som ändrar jobbet kommer med i svaret som pågår. */
async function aside(chat, body, tries = 0) {
  const run = s.runs[chat]
  if (!tries) { run.asides = (run.asides ?? 0) + 1; changed() }
  try {
    const { svar, ask, by } = await post(`fragor/${run.id}/inpass`, { id: body.id, text: body.text })
    if (svar) { s.threads[chat] = [...(s.threads[chat] ?? []).filter(m => m.id !== svar.id), { ...svar, fresh: Date.now() }]; call('kann', { kind: 'latt' }); keep() }
    if (watching(chat)) read(chat)
    // Jobbet hann bli klart, så boten tar det för sig.
    if (ask && !s.runs[chat]) join(chat, ask, by)
  } catch (error) {
    // Samma meddelande igen ger samma svar, så det går att fråga om.
    if (error.lost && tries < 3 && s.runs[chat] === run) { await wait(800 * 2 ** tries); return aside(chat, body, tries + 1) }
    if (!error.lost && ![404, 409].includes(error.status)) s.threads[chat] = s.threads[chat].map(m => m.id === body.id ? { ...m, failed: error.message, body } : m)
    else if (s.runs[chat]) (s.queue[chat] ??= []).push(body)
    else start(chat, body, false)
  }
  run.asides--; changed()
}
/** Samma fråga en gång till. */
export function again(chat, id) {
  const thread = s.threads[chat], at = thread.findIndex(m => m.id === id), question = thread[at]
  if (s.runs[chat]) { if (question.body && between(chat, question.body)) { s.threads[chat] = thread.map(m => m === question ? { ...m, failed: undefined, waits: undefined } : m); aside(chat, question.body) } return }
  s.asked[chat] = id
  s.threads[chat] = thread.slice(0, at + 1).map(m => m === question ? { ...m, failed: undefined, waits: undefined } : m)
  start(chat, question.body ?? { id: uuid(), chat, text: question.text, mode: botOf(chat) || groupOf(chat) ? 'bot' : modeNow().id, tell: true, redo: id, photos: [], files: [] }, !botOf(chat) && !groupOf(chat))
}
/** Ändrar en fråga. Svaret på den gamla försvinner, och ett nytt skrivs. */
export async function change(chat, id, text) {
  delete s.edits[chat]; s.drafts[chat] = ''
  changed()
  // Skrevs svaret fortfarande får det sluta först.
  if (s.runs[chat]) { halt(chat); for (let i = 0; i < 160 && s.runs[chat]; i++) await wait(50) }
  const thread = s.threads[chat] ?? [], at = thread.findIndex(m => m.id === id), old = thread[at]
  if (!old || s.runs[chat]) return
  s.asked[chat] = id
  s.threads[chat] = [...thread.slice(0, at), { ...old, text, at: Date.now(), failed: undefined, waits: undefined, body: undefined }]
  start(chat, { chat, mode: modeNow().id, tell: true, photos: [], files: [], ...old.body, id: uuid(), text, redo: id, edit: true }, true)
}
/** Det som inte kom iväg utan nät skickas när servern svarar igen, om det inte har hunnit bli gammalt. */
let sending = false
const late = m => m?.role === 'du' && m.waits && Date.now() - m.at < 3_600_000 && (m.body || !m.photos?.length && !m.files?.length)
async function resend() {
  if (sending) return
  sending = true
  try {
    for (const [chat, rows] of Object.entries(s.threads)) {
      const last = rows.at(-1)
      if (!late(last) || s.runs[chat]) continue
      // Frågan kan ha kommit fram ändå, fast svaret inte gjorde det.
      await open(chat)
      const now = s.threads[chat]?.at(-1)
      if (!s.lost && now?.id === last.id && late(now) && !s.runs[chat]) again(chat, now.id)
    }
  } finally { sending = false }
}
function start(chat, body, main) {
  const group = groupOf(chat), by = main ? 'hugin' : group ? group.members.find(id => body.text.toLowerCase().includes('@' + look(id).name.toLowerCase())) ?? 'hugin' : chat
  follow(chat, body, { by, main })
}
/** Hakar på ett svar som redan pågår. */
export function join(chat, id, by) {
  const main = !botOf(chat) && !groupOf(chat)
  follow(chat, { id, chat, text: '', mode: 'bot', join: true }, { by: by ?? (main ? 'hugin' : chat), main, joined: true })
}

async function follow(chat, body, { by, main, joined = false }) {
  const run = s.runs[chat] = { id: body.id, by, main, joined, since: joined ? 0 : Date.now(), steps: joined || main ? [] : [{ id: 0, k: 'mejl', t: 'Läser ditt meddelande', first: true }], text: '', typing: false, deep: body.mode === 'djup', stop: new AbortController() }
  const mine = () => s.runs[chat] === run
  let nr = 0, over = null, tries = 0
  const island = doing => call('folj', { chat, title: main ? s.flock.chats.find(c => c.id === chat)?.title ?? 'Chatt' : (groupOf(chat) ?? look(chat)).name, figure: main ? 'prickar' : look(by).shape, color: main ? '#F4F4F4' : look(by).c, doing })
  island('Tänker')
  changed()
  // Vädret och det som ligger nära kräver orten, om man har sagt ja till det. Den skickas med frågan och sparas inte.
  if (main && !joined && wantsPlace(body.text)) { const place = await call('plats').catch(() => null); if (typeof place === 'string' && place) body = { ...body, place } }
  // Raderna spelas upp i tur och ordning, så att en blixtsnabb bot ändå hinner läsa innan den skriver.
  let line = Promise.resolve(), wrote = 0
  const pace = !main && !joined
  const play = row => { line = line.then(async () => {
    if (pace && row.sort === 'svarar' && !wrote) await wait(Math.max(0, run.since + 1100 - Date.now()))
    if (pace && row.sort === 'klar') await wait(Math.max(0, (wrote || run.since + 400) + 900 - Date.now()))
    if (!mine()) return
    if (row.sort === 'titel') { const known = s.flock.chats.find(c => c.id === chat); if (known) known.title = row.text; else s.flock.chats = [{ id: chat, title: row.text, mode: 'chat', updated: Date.now() }, ...s.flock.chats] }
    if (row.sort === 'steg') { run.typing = false; const steps = run.steps.filter(x => !x.first), at = steps.findIndex(x => x.id === row.id); if (at < 0) steps.push(row); else steps[at] = row; run.steps = steps; island(row.t) }
    if (row.sort === 'svarar') { if (!wrote) { wrote = Date.now(); if (!joined) run.took = Math.max(1, Math.round((wrote - run.since) / 1000)); island('Skriver svar') } run.typing = true; run.text += row.text }
    if (row.sort === 'klar') over = row
    changed()
  }) }
  while (!over && mine()) {
    try {
      await stream({ ...body, after: nr }, row => { nr = row.nr; tries = 0; s.lost = false; play(row) }, run.stop.signal)
      await line
      if (!over) throw Object.assign(new Error('avbrutet'), { lost: true })
    } catch (error) {
      await line
      if (over || !mine()) break
      if (!error.lost) { failed(chat, body, joined ? null : error.message); break }
      s.lost = true
      changed()
      // Svaret fortsätter på servern. Var den aldrig framme ligger frågan kvar här.
      if (++tries > 3 && !nr) { failed(chat, body, joined ? null : error.message, !body.talk); break }
      await Promise.race([wait(Math.min(8000, 800 * 2 ** tries)), new Promise(done => { const off = on('fram', () => { off(); done() }) })])
    }
  }
  if (!over || !mine()) return
  delete s.runs[chat]
  if (over.reaktion) mark(chat, over.reaktion.id, over.reaktion.react)
  over.svar.fresh = Date.now()
  if (run.took) s.took[over.svar.id] = run.took
  // Svaret är samma ruta på skärmen före och efter att det blev klart.
  s.same[over.svar.id] = 'svar' + run.id
  // Ibland svarar boten bara med en emoji, eller låter bli att störa.
  if (!over.tyst) s.threads[chat] = [...(s.threads[chat] ?? []).filter(m => m.id !== over.svar.id), over.svar]
  s.lost = false
  if (over.next) {
    s.threads[chat].push({ id: over.next + '-byte', role: 'byte', text: look(over.by).name + ' tar över', by: over.by, at: Date.now() })
    join(chat, over.next, over.by)
  } else {
    call('klar', { chat })
    if (!main) beGlad(by)
    if (watching(chat)) { read(chat); call('kann', { kind: 'klar' }) }
    const more = s.queue[chat]
    if (more) { delete s.queue[chat]; start(chat, { ...more[0], text: more.map(m => m.text).join('\n\n'), photos: more.flatMap(m => m.photos).slice(0, 4), files: more.flatMap(m => m.files) }, main) }
  }
  keep()
  // Det som sades mitt i jobbet kan ha fått ett svar till.
  if (run.asides !== undefined && watching(chat)) open(chat); else refresh()
  changed()
}
function failed(chat, body, why, waits = false) {
  delete s.runs[chat]
  call('klar', { chat })
  if (why) s.threads[chat] = (s.threads[chat] ?? []).map(m => m.id === (body.redo ?? body.id) ? { ...m, failed: why, body, ...(waits && { waits }) } : m)
  keep()
  changed()
}
/** Ett minne som användaren ångrade syns inte mer i svaret. */
export function forgot(chat, id, memory) { s.threads[chat] = (s.threads[chat] ?? []).map(m => m.id === id ? { ...m, steps: m.steps.filter(x => x[2]?.minne !== memory) } : m); keep(); changed() }
const mark = (chat, id, react) => { s.threads[chat] = (s.threads[chat] ?? []).map(m => m.id === id && JSON.stringify(m.react ?? []) !== JSON.stringify(react ?? []) ? { ...m, react: react?.length ? react : undefined, popped: Date.now() } : m); changed() }
/** Sätter en emoji på det en bot har skrivit. Samma emoji en gång till tar bort den. Var det svaret på en fråga börjar boten jobba. */
export async function react(chat, m, emoji) {
  const before = m.react ?? [], to = before.find(r => !r.by)?.e === emoji ? null : emoji
  mark(chat, m.id, [...before.filter(r => r.by), ...(to ? [{ by: null, e: to }] : [])])
  try {
    const { react, ask, by } = await post('reaktioner/' + m.id, { emoji: to })
    mark(chat, m.id, react); keep()
    if (ask) join(chat, ask, by)
  } catch (error) { mark(chat, m.id, before); trouble(error) }
}
let calm
function beGlad(id) { s.glad = id; clearTimeout(calm); calm = setTimeout(() => { s.glad = null; changed() }, 2600) }
export function halt(chat) { const run = s.runs[chat]; if (run) { run.halted = true; post(`fragor/${run.id}/stopp`).catch(() => {}); changed() } }

/** Knappen i ett vitt kort. Mejl och kalender öppnas i telefonen, och räknas först när användaren har skickat eller sparat. */
export async function approve(chat, message, card) {
  if (card.kind === 'mejl') {
    const how = await call('mejl', { to: card.to ?? [], subject: card.subject ?? '', body: card.quote })
    if (how === 'saknas') { s.trouble = 'Det finns inget mejlkonto i telefonen. Lägg till ett i Inställningar, eller kopiera texten.'; return changed() }
    if (how !== 'skickat') return
  }
  if (card.kind === 'kalender' && await call('kalender', { title: card.title, start: card.start, end: card.end, place: card.place ?? '', notes: card.quote }) !== 'sparat') return
  const set = state => { s.threads[chat] = s.threads[chat].map(m => m.id === message.id ? { ...m, cards: m.cards.map(c => c.id === card.id ? { ...c, state } : c) } : m); changed() }
  set('ja')
  s.flock.waiting = s.flock.waiting.filter(w => w.id !== card.id)
  try {
    const { svar, ask } = await post('kort/' + card.id)
    if (ask) return join(chat, ask, message.by)
    if (!svar) return refresh()
    const run = s.runs[chat] = { id: svar.id, by: message.by, since: Date.now(), steps: [{ id: 1, k: card.kind === 'mejl' ? 'upp' : 'kalender', t: card.kind === 'mejl' ? 'Skickar mejlet' : 'Lägger in tiden' }], text: '', typing: false, stop: new AbortController() }
    changed(); await wait(1100); run.typing = true; changed(); await wait(900)
    delete s.runs[chat]
    s.threads[chat] = [...s.threads[chat], svar]
    beGlad(message.by)
    refresh()
  } catch (error) { set('väntar'); s.trouble = error.message }
  changed()
}

export async function dropChat(id) { await erase('chattar/' + id); s.flock.chats = s.flock.chats.filter(c => c.id !== id); delete s.threads[id]; if (s.chat === id) s.chat = null; keep(); changed() }
export async function dropBot(id) { await erase('bottar/' + id); delete s.threads[id]; await refresh() }
export async function dropGroup(id) { await erase('grupper/' + id); delete s.threads[id]; await refresh() }
export const trouble = error => { s.trouble = error.message; changed() }

// En kopia i telefonen, så att allt går att läsa utan nät.
let saving
export function keep() {
  clearTimeout(saving)
  saving = setTimeout(() => {
    const threads = {}
    let size = 0
    for (const [chat, rows] of Object.entries(s.threads).sort((a, b) => (b[1].at(-1)?.at ?? 0) - (a[1].at(-1)?.at ?? 0))) {
      const text = JSON.stringify(rows.slice(-80).map(({ shown, body, fresh, popped, ...m }) => m))
      if ((size += text.length) > 3_000_000) break
      threads[chat] = JSON.parse(text)
    }
    call('spara', { name: 'lager', text: JSON.stringify({ flock: { ...s.flock, open: [] }, threads, mode: s.mode, voice: s.voice, art: { now: art.now, left: art.left }, took: Object.fromEntries(Object.entries(s.took).slice(-300)) }) })
  }, 1200)
}

/** Chatten som är framme, om det är en. */
const facing = () => here().name === 'bot' ? here().chat : here().name === 'chatt' ? s.chat : null
/** iOS stänger ofta sidan när appen ligger i bakgrunden. Därför sparas var man är och det man höll på att skriva när appen lämnas. */
function leave(view = s.view) {
  const known = k => ['ny', 'flock'].includes(k) || k in s.threads
  const drafts = Object.fromEntries(Object.entries(s.drafts).map(([k, text]) => [k, s.edits[k]?.was ?? text]).filter(([k, text]) => text.trim() && known(k)))
  call('spara', { name: 'har', text: JSON.stringify({ at: Date.now(), chat: view.length ? s.chat : null, view: view.filter(v => ['chatt', 'flock', 'bot'].includes(v.name)).map(({ name, chat }) => ({ name, chat })), drafts }) })
}
/** Tillbaka till samma ställe, om man var här nyss. */
function comeBack({ at, chat, view = [] }) {
  if (!(Date.now() - at < 30 * 60_000)) return
  s.chat = chat ?? null
  s.view = [s.view[0], ...view.slice(1).filter(v => v.name !== 'bot' || botOf(v.chat) || groupOf(v.chat)).map(v => ({ ...v, nr: ++views }))]
  // Platsen gäller en gång. Skulle den krascha sidan börjar nästa försök från början.
  leave([])
}

export async function begin() {
  const first = await call('start')
  s.paired = !!first.paired
  try { const { flock, threads, mode, voice, took, art: seen } = JSON.parse(first.saved ?? '{}'); if (Array.isArray(seen?.left)) Object.assign(art, { now: seen.now, left: seen.left }); Object.assign(s, { flock: { ...EMPTY, ...flock }, threads: threads ?? {}, mode: ['snabb', 'djup', 'rak'][mode] ?? mode ?? 'snabb', voice: voice ?? 0, took: took ?? {} }) } catch { }
  // Startar sidan om i bakgrunden är det ingen som tittar, och då får inget räknas som läst.
  s.active = !first.bak
  try { const was = JSON.parse(first.har || '{}'); Object.assign(s.drafts, was.drafts); if (s.paired && !first.chat && !first.ga) comeBack(was) } catch { }
  s.ready = true
  on('fram', () => { s.active = true; refresh(); if (facing()) open(facing()) })
  on('bak', () => { s.active = false; clearTimeout(timer); leave() })
  on('ihop', () => { s.paired = true; s.trouble = ''; refresh() })
  on('nekad', ({ why }) => { s.trouble = why; changed() })
  on('chatt', ({ chat }) => openLink(chat))
  on('ga', ({ to }) => visit(to))
  if (first.chat) openLink(first.chat); else if (s.paired && s.active) { refresh(); if (facing()) open(facing()) }
  if (first.ga) visit(first.ga)
  changed()
}
/** Trycket på en notis eller i Dynamic Island. */
async function openLink(chat) {
  if (!botOf(chat) && !groupOf(chat)) await refresh()
  if (botOf(chat) || groupOf(chat)) { if (here().name === 'bot' && here().chat === chat) return open(chat); s.view = [{ name: 'chatt' }, { name: 'flock' }]; go('bot', { chat }) } else openMain(chat)
}
