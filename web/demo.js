// Exemplen ur designunderlaget. De används bara när bygget tar sina bilder och när skärmarna jämförs med designen.
// Allt är påhittat, och inget härifrån syns i appen på telefonen.
const today = (h, m) => { const d = new Date(); d.setHours(h, m, 0, 0); return d.getTime() }, DAY = 86_400_000
const B = (id, name, role, figure, color, state, line, at, more = {}) => ({ id, name, role, figure, color, on: true, careful: true, drive: 1, when: null, days: null, times: null, next: null, cards: 0, unread: false, state, line, at, ...more })
const bots = () => [
  B('hugin', 'Hugin', 'Samordnar flocken', 'korp', '#F4F4F4', 'vaken', 'Kassan är lagad. Resten rullar.', today(9, 12)),
  B('duva', 'Duvan', 'Sköter mejlen', 'duva', '#A9B8FF', 'väntar', 'Får jag skicka svaret till Karin?', today(9, 10), { cards: 1 }),
  B('hack', 'Hackspetten', 'Hittar buggar', 'hackspett', '#FF7A66', 'jobbar', 'Testar språkbyte på Android', today(8, 55)),
  B('gok', 'Göken', 'Håller tiden', 'gok', '#FFC65C', 'nytt', 'Tandläkaren är flyttad till torsdag', today(8, 40), { unread: true, days: [1, 2, 3, 4, 5], times: ['07.30', '20.00'], drive: 2 }),
  B('uggla', 'Ugglan', 'Läser på om natten', 'uggla', '#C9A6FF', 'sover', 'Rapporten om värmepumpar är klar', today(6, 0)),
  B('skata', 'Skatan', 'Samlar kvitton', 'skata', '#7FE0B4', 'behöver', 'Butiken vill ha en kod', today(9, 10))
]
let n = 0
const id = () => 'd' + ++n
const du = (at, text) => ({ id: id(), role: 'du', at, text }), nous = (at, by, text, more = {}) => ({ id: id(), role: 'nous', at, by, text, ...more })
const card = (title, quote, yes) => [{ id: id(), title, quote, yes, kind: 'annat', state: 'väntar' }]
const threads = () => ({
  hugin: [du(today(9, 12), 'Hur går det för flocken?'), nous(today(9, 12), 'hugin', 'Kassan är lagad. Duvan väntar på ditt ja, både där och för ett mejl till Karin.\n\nSkatan behöver en kod från dig. Resten är tyst, på det bra sättet.')],
  duva: [du(today(9, 8), 'Svara på kundmejlen, men fråga mig innan du skickar.'), nous(today(9, 8), 'duva', 'Bara ett mejl behöver ett riktigt svar. Resten är nyhetsbrev.', { steps: [['mejl', 'Läste 14 mejl'], ['lamna', 'Gav en faktura till Skatan'], ['penna', 'Skrev ett svar']], cards: card('Svar till Karin på Exempelbygg', 'Hej Karin! Leveransen kommer på torsdag före lunch. Hör av dig om en annan dag passar bättre.', 'Skicka') })],
  hack: [du(today(8, 55), 'Appen kraschar när man byter språk. Ta reda på varför.'), nous(today(8, 55), 'hack', 'Det händer bara på finska. Jag testar en lösning nu, du kan titta på.')],
  gok: [{ ...du(today(8, 40), 'Tandläkaren krockar med styrelsemötet.'), react: [{ by: 'gok', e: '👍' }] }, nous(today(8, 40), 'gok', 'Klart. Jag la in en halvtimme extra före, för du går aldrig hemifrån i tid.', { steps: [['webb', 'Hittade en ledig tid'], ['kalender', 'Bokade om till torsdag 8.30']], react: [{ by: null, e: '❤️' }] })],
  uggla: [du(today(22, 15) - DAY, 'Jämför värmepumpar till ett hus från 1972. Ta natten på dig.'), nous(today(22, 15) - DAY, 'uggla', 'Tre modeller passar huset och en av dem är märkbart tystare. Vill du ha hela rapporten eller bara mitt val?', { steps: [['webb', 'Sökte 9 gånger och läste 41 sidor', [['webb', 'Sökte efter tyst luftvärmepump test'], ['webb', 'Läste energimyndigheten.se'], ['webb', 'Läste tre tillverkares datablad']]], ['penna', 'Skrev en rapport']] })],
  skata: [du(today(9, 10), 'Lägg in kvittona från november.'), nous(today(9, 10), 'skata', '31 kvitton är inlagda. Två saknar moms, så jag hämtar den från butiken.')],
  kassan: [du(today(9, 5), 'Kunderna klagar på kassan. Laga den och svara dem.'), nous(today(9, 5), 'hugin', 'Hackspetten tar felet. Duvan skriver svaren men väntar tills det är lagat.'), { id: id(), role: 'byte', by: 'hack', at: today(9, 5), text: 'Hackspetten tar över' },
    nous(today(9, 5), 'hack', 'Lagat. En tom varukorg kraschade appen. Duvan, din tur.'), { id: id(), role: 'byte', by: 'duva', at: today(9, 5), text: 'Duvan tar över' },
    nous(today(9, 5), 'duva', '', { cards: card('Duvan vill skicka åtta svar', 'Hej! Felet i kassan är lagat och din varukorg finns kvar.', 'Skicka alla') })]
})
const QA = [
  ['Varför är himlen svart på natten?', 'Bra fråga, för egentligen borde den lysa. Om universum var oändligt gammalt och fullt av stjärnor skulle blicken alltid träffa en stjärna, åt vilket håll du än tittade.\n\nMen universum har en ålder. Ljuset från det mesta där ute har inte hunnit fram än, och det äldsta har töjts ut till mikrovågor som ögat inte ser.\n\nSå mörkret du ser är i praktiken en åldersgräns. Gåtan kallas Olbers paradox.'],
  ['Skriv ett rakt nej till ett möte', '”Hej! Jag hoppar över det här mötet, jag tillför inget där. Skicka gärna besluten efteråt så läser jag dem.”\n\nIngen ursäkt, ingen påhittad krock i kalendern. Vill du ha den lite mjukare?'],
  ['Hur länge ska ägget koka?', 'Från kylskåpet rakt ner i kokande vatten: 6 minuter för rinnande gula, 8 för krämig, 10 för fast.\n\nKyl det i kallt vatten direkt efteråt. Annars fortsätter det koka medan du letar efter kaviaren.'],
  ['Vad kan jag bjuda sex personer på? En är vegetarian, det är Karin.', 'En stor gryta med kikärtor, tomat och spenat. Den sköter sig själv på spisen, och alla kan äta av samma.\n\nStäll fram bröd, yoghurt och något syrligt bredvid. Då märker ingen att det var enkelt.', { steps: [['penna', 'La på minnet: Karin är vegetarian', { minne: 7, text: 'Karin är vegetarian' }]] }]
]
const VOICE = 'Tänk dig en virvel i badkaret, fast i själva rymden. Kommer du för nära hinner ingenting simma därifrån. Inte ens ljuset.'
const wait = ms => new Promise(done => setTimeout(done, ms))
const JOB = 'Du håller tiden. Du påminner, håller reda på vad som händer när och säger till när något krockar.\n- Titta på de närmaste dagarna varje morgon.\n- Räkna ut när det är dags att gå, med lite marginal.\n- Säg till dagen före om något behöver förberedas.\n- Fråga hellre en gång för mycket än att gissa en tid.'

/** Sidan i datorn, ritad som i designen. */
function page(state) {
  const text = (x, y, size, words, more = '') => `<text x="${x}" y="${y}" font-size="${size}" ${more}>${words}</text>`, mine = state === 'du', inside = state === 'kor' || state === 'klar', vat = state === 'klar' ? ['49,80 kr moms', '236 kr moms'] : ['Hämtar', 'Hämtar']
  const login = text(24, 38, 24, 'Skriv koden', 'font-weight="600"') + text(24, 65, 16, 'Vi har skickat sex siffror till ditt', 'fill="#3D3D3D"') + text(24, 87, 16, 'mobilnummer.', 'fill="#3D3D3D"') + `<rect x="${mine ? 25 : 24.5}" y="${mine ? 110 : 109.5}" width="${mine ? 308 : 309}" height="${mine ? 50 : 51}" rx="14" fill="${mine ? '#fff' : 'none'}" stroke="${mine ? '#000' : '#9A9A9A'}" stroke-width="${mine ? 2 : 1}"/><rect x="24" y="173" width="310" height="52" rx="26" fill="#D0D0D0"/>` + text(179, 205, 16, 'Fortsätt', 'font-weight="600" fill="#4A4A4A" text-anchor="middle"')
  const row = (y, day, sum, tax) => `<path d="M24 ${y}H334" stroke="#C9C9C9"/>` + text(24, y + 32, 16, day) + text(24, y + 54, 16, sum, 'fill="#4A4A4A"') + text(334, y + 32, 16, tax, 'font-weight="600" text-anchor="end"')
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 358 661" font-family="-apple-system, system-ui, sans-serif"><rect width="358" height="661" fill="#F4F4F4"/>${inside ? text(24, 38, 24, 'Dina köp', 'font-weight="600"') + row(60, '12 november', '249 kr', vat[0]) + row(135, '20 november', '1 180 kr', vat[1]) : login}</svg>`)
}

/** `scen` säger vilken skärm som visas först, till exempel flock, duva eller rost. */
export function demo(scen, tell) {
  const flock = bots(), talk = threads()
  let pc = 'behover', version = 1, mode = 0
  const [where, extra] = scen.split('.')
  const saved = { flock: {}, threads: {}, mode: 0, voice: 0 }
  const answers = {
    laget: () => ({ chats: QA.map(([title], i) => ({ id: 'q' + i, title, mode: 'chat', updated: today(8, 0) - i * DAY })), brains: [], brain: 'claude', bots: flock, groups: [{ id: 'kassan', name: 'Kassan', role: 'Tre bottar löser det ihop', members: ['hugin', 'hack', 'duva'], cards: 1, unread: false, state: 'väntar', line: 'Duvan: Åtta svar är klara', at: today(9, 5) }],
      waiting: [{ id: 'k1', chat: 'duva', bot: 'duva', title: 'Svar till Karin' }, { id: 'k2', chat: 'kassan', bot: 'duva', title: 'Åtta svar' }].slice(0, talk.duva[1].cards[0].state === 'väntar' ? 2 : 1), open: [{ id: 'finska', chat: 'hack', by: 'hack' }],
      dator: { bot: 'skata', state: pc, task: '', button: 'Skriv koden', steps: [['webb', 'Öppnade butikens sida'], ['nyckel', 'Väntar på en kod från dig']], others: [{ bot: 'hack', state: 'kor', task: 'testar finska', steps: [] }] } }),
    dator: () => { const inside = pc === 'kor' || pc === 'klar'; return { version, bot: 'skata', chat: 'skata', state: pc, task: 'hämtar moms till två kvitton', address: 'butiken.example/' + (inside ? 'mina-kop' : 'logga-in'), title: 'Butiken', w: 358, h: 661, nr: version, bild: page(pc), fields: pc === 'du' ? [{ x: .067, y: .166, w: .866, h: .079, keys: 'numeric', fill: 'one-time-code', name: 'Kod' }] : [], others: [{ bot: 'hack', task: 'testar finska', state: 'kor' }],
      steps: [['webb', 'Öppnade butikens sida'], ['nyckel', inside ? 'Loggade in med din kod' : pc === 'du' ? 'Du loggar in' : 'Väntar på en kod från dig'], ...(inside ? [['penna', pc === 'klar' ? 'La in momsen på båda kvittona' : 'Hämtar momsen']] : [])] } }
  }
  // Som servern: strax före träffen, vid ett helt ord.
  const cut = (text, hit) => { const at = text.lastIndexOf(' ', Math.max(0, hit - 24)) + 1; return (at ? '…' : '') + text.slice(at, at + 110) }
  async function http({ way, path, body }) {
    const [what, one, two] = path.split('?')[0].split('/')
    if (what === 'chattar') { const i = /^q(\d)$/.exec(one)?.[1]; return i ? [du(today(8, 0), QA[i][0]), nous(today(8, 0), undefined, QA[i][1], QA[i][2])] : talk[one] ?? [] }
    if (what === 'sok') {
      const q = decodeURIComponent(path.split('q=')[1] ?? '').toLowerCase(), all = [...QA.map(([, text], i) => ({ id: 'q' + i, at: today(8, 0) - i * DAY, text })), ...Object.entries(talk).map(([id, rows]) => ({ id, ...rows.at(-1), id }))]
      return all.filter(m => m.text.toLowerCase().includes(q)).map(({ id, at, text }) => ({ id, at, snippet: cut(text, text.toLowerCase().indexOf(q)) }))
    }
    if (what === 'dator' && way === 'POST') { pc = two === 'ta' ? 'du' : 'kor'; version++; if (pc === 'kor') setTimeout(() => { pc = 'klar'; version++ }, 7600); return answers.dator() }
    if (what === 'dator') { if (path.includes('efter=' + version)) await wait(1000); return answers.dator() }
    if (what === 'bottar' && way === 'POST') { await wait(400); return Object.assign(flock.find(b => b.id === one) ?? {}, JSON.parse(body ?? '{}')) }
    if (what === 'bottar') return { ...flock.find(b => b.id === one), job: JOB, memory: [{ id: 1, text: 'Går aldrig hemifrån i tid', at: today(8, 0) }, { id: 2, text: 'Tar bussen till jobbet på tisdagar', at: today(8, 0) }], wakes: [] }
    if (what === 'minnen' && way === 'POST' && !one) { await wait(1200); return { added: ['Vill ha korta svar utan rubriker', 'Tål inte nötter', 'Planerar att springa ett lopp i maj 2027'].map((text, i) => ({ id: 10 + i, text, at: Date.now() })), full: false } }
    if (what === 'fragor' && two === 'inpass') { await wait(900); return { svar: nous(Date.now(), 'hack', 'Svenska och engelska fungerar. Jag testar finskan just nu.') } }
    if (what === 'reaktioner') return { react: [{ by: null, e: JSON.parse(body).emoji }] }
    if (what === 'kort') return { svar: nous(Date.now(), 'duva', 'Skickat. Jag säger till när Karin svarar.') }
    return answers[what]?.() ?? { ok: true }
  }
  async function strom({ id: stream, body }) {
    const ask = JSON.parse(body), out = row => tell('rader', { id: stream, text: JSON.stringify({ nr: ++n, ...row }) + '\n' }), hit = QA.find(([q]) => q === ask.text)
    if (ask.join) { ['Svenska fungerar', 'Engelska fungerar', 'Testar finska'].forEach((t, i) => out({ sort: 'steg', id: i + 1, k: 'kod', t, klar: t })); return new Promise(() => {}) }
    const look = (id, t, klar) => out({ sort: 'steg', id, k: id === 1 ? 'webb' : 'penna', t, klar })
    await wait(700)
    if (hit === QA[0]) { look(1, 'Letar efter en bra källa', 'Hittade tre källor'); await wait(900) }
    await wait(extra === 'vantar' ? 60_000 : 500)
    const text = ask.talk ? VOICE : hit?.[1] ?? 'Hej från provet.'
    for (const part of text.match(/[\s\S]{1,14}/g)) { out({ sort: 'svarar', text: part }); await wait(16) }
    const svar = nous(Date.now(), undefined, text, hit === QA[0] ? { steps: [['webb', 'Hittade tre källor']] } : {})
    talk[ask.chat] = [...(talk[ask.chat] ?? []), du(Date.now(), ask.text), svar]
    out({ sort: 'klar', svar })
    return { status: 200, text: '' }
  }
  const scenes = {
    chatt: null, svar: null, flock: ['flock'], nybot: ['nybot'], andra: ['andra', { bot: 'gok' }], hamta: ['hamta'], rost: ['rost'], dator: ['dator'],
    ...Object.fromEntries(['hugin', 'duva', 'hack', 'gok', 'uggla', 'skata', 'kassan'].map(chat => [chat, ['bot', { chat }]]))
  }
  // En notis eller en genväg som öppnade appen går före skärmen som skulle visas.
  let started
  const begun = new Promise(done => { started = done })
  setTimeout(async () => {
    const { go, s, changed } = await import('./lib/lager.js'), press = label => document.querySelector(`[aria-label="${label}"]`)?.click()
    if (await begun) return
    if (scenes[where]) go(...scenes[where]); s.way = ''; changed()
    await wait(120)
    if (where === 'svar') (await import('./vyer/chatt.js')).ask(QA[0][0])
    if (extra === 'lage') document.querySelector('header button:nth-of-type(2)').click()
    if (extra === 'meny') press('Öppna menyn')
    if (extra === 'sok') { press('Öppna menyn'); await wait(600); press('Sök'); const field = document.querySelector('.sokfalt input'); field.value = 'svar'; field.dispatchEvent(new Event('input', { bubbles: true })) }
    if (extra?.startsWith('motiv-')) { (await import('./lib/motiv.js')).art.only = extra.slice(6); changed() }
    if (extra === 'nyar') { (await import('./lib/nyar.js')).party.on = true; changed() }
    if (extra === 'minne' || extra === 'andra') { tell('chatt', { chat: 'q3' }); await wait(500) }
    if (extra === 'andra') { document.querySelector('.fraga').dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true })); await wait(400); const b = document.querySelector('.valen button'); b.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true })); b.click() }
    if (where === 'dator' && extra) { pc = extra; version++ }
    if (where === 'rost') { tell('hor', { text: 'Förklara svarta hål som om jag vore tolv.', slut: true }) }
    if (extra === 'paus') setTimeout(() => press('Pausa'), 2500)
    if (extra === 'val') document.querySelector('.bubbla').dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true }))
    if (extra === 'at') { s.drafts.kassan = '@'; changed() }
    if (extra === 'skriv') { s.drafts[where === 'chatt' ? 'ny' : where] = 'Kan du titta på det här'; changed() }
  }, 60)
  const others = {
    async start() { const { ga, chat } = await window.webkit?.messageHandlers?.hugin?.postMessage({ what: 'start' }) ?? {}; setTimeout(() => started(ga ?? chat)); return { paired: true, saved: JSON.stringify(saved), ga, chat } },
    http: async more => ({ status: 200, text: JSON.stringify(await http(more)) }), strom,
    rost({ do: what, id: line }) {
      if (what === 'sag') setTimeout(async () => { tell('sager', { id: line }); for (let i = 0; i < 30; i++) { tell('niva', { v: Math.random() }); await wait(90) } tell('niva', { v: 0 }); if (extra !== 'paus') tell('sagt', { id: line }) }, 60)
      return {}
    }
  }
  return (what, data = {}) => Promise.resolve(others[what]?.(data) ?? null)
}
