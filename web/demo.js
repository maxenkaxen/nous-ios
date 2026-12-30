// Exemplen ur designunderlaget. De används bara när bygget tar sina bilder och när skärmarna jämförs med designen.
// Allt är påhittat, och inget härifrån syns i appen på telefonen.
const today = (h, m) => { const d = new Date(); d.setHours(h, m, 0, 0); return d.getTime() }, DAY = 86_400_000
const B = (id, name, role, figure, color, state, line, at, more = {}) => ({ id, name, role, figure, color, on: true, careful: true, drive: 1, when: null, days: null, times: null, next: null, cards: 0, unread: false, state, line, at, ...more })
const bots = () => [
  B('hugin', 'Hugin', 'Samordnar flocken', 'korp', '#F4F4F4', 'vaken', 'Kassan är lagad. Resten rullar.', today(9, 12)),
  B('duva', 'Duvan', 'Sköter mejlen', 'duva', '#A9B8FF', 'väntar', 'Får jag skicka svaret till Karin?', today(9, 10), { cards: 1 }),
  B('hack', 'Hackspetten', 'Hittar buggar', 'hackspett', '#FF7A66', 'jobbar', 'Testar språkbyte på Android', today(8, 55)),
  B('gok', 'Göken', 'Håller tiden', 'gok', '#FFC65C', 'nytt', 'Tandläkaren är flyttad till torsdag', today(8, 40), { unread: true }),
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
  gok: [du(today(8, 40), 'Tandläkaren krockar med styrelsemötet.'), nous(today(8, 40), 'gok', 'Klart. Jag la in en halvtimme extra före, för du går aldrig hemifrån i tid.', { steps: [['webb', 'Hittade en ledig tid'], ['kalender', 'Bokade om till torsdag 8.30']] })],
  uggla: [du(today(22, 15) - DAY, 'Jämför värmepumpar till ett hus från 1972. Ta natten på dig.'), nous(today(22, 15) - DAY, 'uggla', 'Tre modeller passar huset och en av dem är märkbart tystare. Vill du ha hela rapporten eller bara mitt val?', { steps: [['webb', 'Läste 41 sidor'], ['penna', 'Skrev en rapport']] })],
  skata: [du(today(9, 10), 'Lägg in kvittona från november.'), nous(today(9, 10), 'skata', '31 kvitton är inlagda. Två saknar moms, så jag hämtar den från butiken.')],
  kassan: [du(today(9, 5), 'Kunderna klagar på kassan. Laga den och svara dem.'), nous(today(9, 5), 'hugin', 'Hackspetten tar felet. Duvan skriver svaren men väntar tills det är lagat.'), { id: id(), role: 'byte', by: 'hack', at: today(9, 5), text: 'Hackspetten tar över' },
    nous(today(9, 5), 'hack', 'Lagat. En tom varukorg kraschade appen. Duvan, din tur.'), { id: id(), role: 'byte', by: 'duva', at: today(9, 5), text: 'Duvan tar över' },
    nous(today(9, 5), 'duva', '', { cards: card('Duvan vill skicka åtta svar', 'Hej! Felet i kassan är lagat och din varukorg finns kvar.', 'Skicka alla') })]
})
const QA = [
  ['Varför är himlen svart på natten?', 'Bra fråga, för egentligen borde den lysa. Om universum var oändligt gammalt och fullt av stjärnor skulle blicken alltid träffa en stjärna, åt vilket håll du än tittade.\n\nMen universum har en ålder. Ljuset från det mesta där ute har inte hunnit fram än, och det äldsta har töjts ut till mikrovågor som ögat inte ser.\n\nSå mörkret du ser är i praktiken en åldersgräns. Gåtan kallas Olbers paradox.'],
  ['Skriv ett rakt nej till ett möte', '”Hej! Jag hoppar över det här mötet, jag tillför inget där. Skicka gärna besluten efteråt så läser jag dem.”\n\nIngen ursäkt, ingen påhittad krock i kalendern. Vill du ha den lite mjukare?'],
  ['Hur länge ska ägget koka?', 'Från kylskåpet rakt ner i kokande vatten: 6 minuter för rinnande gula, 8 för krämig, 10 för fast.\n\nKyl det i kallt vatten direkt efteråt. Annars fortsätter det koka medan du letar efter kaviaren.']
]
const VOICE = 'Tänk dig en virvel i badkaret, fast i själva rymden. Kommer du för nära hinner ingenting simma därifrån. Inte ens ljuset.'
const MOTIFS = [
  { id: 'm1', n: 0, alt: 'Exempelbild 1', svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid slice"><rect width="400" height="400" fill="#141B3D"/><circle cx="222" cy="176" r="122" fill="#F3EAD2"/><circle cx="180" cy="140" r="17" fill="#E3D7B8"/><circle cx="268" cy="236" r="24" fill="#E3D7B8"/><circle cx="286" cy="138" r="9" fill="#E3D7B8"/><path d="M0 330C60 316 120 332 190 322 260 312 330 330 400 306V400H0Z" fill="#05070F"/><path d="M84 322 102 298C130 262 158 214 192 190 200 160 222 146 246 150 260 152 268 156 274 163 296 160 318 172 324 195 308 186 291 187 275 193 273 230 256 264 222 281 198 293 168 293 150 291L110 328Z" fill="#05070F"/><path d="M196 284 190 326M216 280 214 324" stroke="#05070F" stroke-width="6"/><circle cx="252" cy="169" r="4" fill="#F3EAD2"/></svg>` },
  { id: 'm2', n: 1, alt: 'Exempelbild 2', svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid slice"><rect width="400" height="400" fill="#A9B8FF"/><circle cx="286" cy="120" r="46" fill="#FFF6E0"/><path d="M0 238 70 168 118 210 196 116 262 196 312 158 400 236V400H0Z" fill="#6E80D6"/><path d="M196 116 170 148 190 160 204 146 222 164 232 160Z" fill="#EEF1FF"/><path d="M0 296 92 224 158 276 240 212 326 282 400 246V400H0Z" fill="#3B4A9C"/><path d="M0 352C80 316 150 346 226 326 300 308 350 330 400 318V400H0Z" fill="#141B3D"/><g fill="#0A0E22"><path d="M126 104C116 88 96 78 70 82 88 88 96 98 106 108 114 115 120 117 126 117L122 131 132 122 138 129 139 115C150 112 160 102 170 88 178 76 192 70 208 72 186 62 162 68 148 84 141 92 134 99 126 104Z"/><path transform="translate(236 128) scale(.42)" d="M126 104C116 88 96 78 70 82 88 88 96 98 106 108 114 115 120 117 126 117L122 131 132 122 138 129 139 115C150 112 160 102 170 88 178 76 192 70 208 72 186 62 162 68 148 84 141 92 134 99 126 104Z"/><path transform="translate(24 150) scale(.3)" d="M126 104C116 88 96 78 70 82 88 88 96 98 106 108 114 115 120 117 126 117L122 131 132 122 138 129 139 115C150 112 160 102 170 88 178 76 192 70 208 72 186 62 162 68 148 84 141 92 134 99 126 104Z"/></g></svg>` },
  { id: 'm3', n: 2, alt: 'Exempelbild 3', svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid slice"><rect width="400" height="400" fill="#E8ECF7"/><path d="M-20 420C0 250 90 96 236 96 296 96 336 124 356 170L470 236 344 262C324 366 220 430-20 420Z" fill="#0C1022"/><path d="M356 170C390 178 430 204 470 236L344 262C352 232 358 200 356 170Z" fill="#262D4D"/><circle cx="276" cy="168" r="21" fill="#A9B8FF"/><circle cx="279" cy="168" r="11" fill="#0C1022"/><circle cx="284" cy="163" r="4" fill="#fff"/><path d="M52 300C80 220 130 160 200 134M84 330C108 252 154 198 216 172M124 350C146 288 184 240 238 214M170 362C188 318 218 282 262 258" fill="none" stroke="#3B4A9C" stroke-width="5" stroke-linecap="round"/><g fill="#fff"><circle cx="40" cy="60" r="7"/><circle cx="116" cy="112" r="6"/><circle cx="170" cy="40" r="5"/><circle cx="330" cy="58" r="8"/><circle cx="374" cy="120" r="5"/><circle cx="66" cy="184" r="5"/><circle cx="180" cy="210" r="6"/><circle cx="110" cy="280" r="7"/><circle cx="250" cy="320" r="6"/></g></svg>` },
  { id: 'm4', n: 3, alt: 'Exempelbild 4', svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid slice"><rect width="400" height="400" fill="#0A0E22"/><circle cx="200" cy="420" r="250" fill="#1E2A63"/><circle cx="200" cy="440" r="196" fill="#3B4A9C"/><circle cx="200" cy="456" r="138" fill="#8494EA"/><circle cx="200" cy="470" r="82" fill="#F3EAD2"/><g fill="#000"><path transform="translate(-160 -20) scale(2.6)" d="M126 104C116 88 96 78 70 82 88 88 96 98 106 108 114 115 120 117 126 117L122 131 132 122 138 129 139 115C150 112 160 102 170 88 178 76 192 70 208 72 186 62 162 68 148 84 141 92 134 99 126 104Z"/></g><g fill="#F3EAD2"><circle cx="50" cy="60" r="2.5"/><circle cx="120" cy="34" r="2"/><circle cx="214" cy="70" r="2.5"/><circle cx="300" cy="40" r="2"/><circle cx="356" cy="96" r="3"/><circle cx="82" cy="128" r="2"/></g></svg>` }
]
const wait = ms => new Promise(done => setTimeout(done, ms))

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
      steps: [['webb', 'Öppnade butikens sida'], ['nyckel', inside ? 'Loggade in med din kod' : pc === 'du' ? 'Du loggar in' : 'Väntar på en kod från dig'], ...(inside ? [['penna', pc === 'klar' ? 'La in momsen på båda kvittona' : 'Hämtar momsen']] : [])] } },
    motiv: () => ({ runda: 'r1', prompt: 'En korp över fjället i fullmåne', klar: extra !== 'vantar', bilder: extra === 'vantar' ? [] : MOTIFS })
  }
  async function http({ way, path }) {
    const [what, one, two] = path.split('?')[0].split('/')
    if (what === 'chattar') { const i = /^q(\d)$/.exec(one)?.[1]; return i ? [du(today(8, 0), QA[i][0]), nous(today(8, 0), undefined, QA[i][1])] : talk[one] ?? [] }
    if (what === 'dator' && way === 'POST') { pc = two === 'ta' ? 'du' : 'kor'; version++; if (pc === 'kor') setTimeout(() => { pc = 'klar'; version++ }, 7600); return answers.dator() }
    if (what === 'dator') { if (path.includes('efter=' + version)) await wait(1000); return answers.dator() }
    if (what === 'bottar' && way === 'POST') { await wait(400); return {} }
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
    out({ sort: 'klar', svar: nous(Date.now(), undefined, text, hit === QA[0] ? { steps: [['webb', 'Hittade tre källor']] } : {}) })
    return { status: 200, text: '' }
  }
  const scenes = {
    chatt: null, svar: null, flock: ['flock'], nybot: ['nybot'], bild: ['bild'], rost: ['rost'], dator: ['dator'],
    ...Object.fromEntries(['hugin', 'duva', 'hack', 'gok', 'uggla', 'skata', 'kassan'].map(chat => [chat, ['bot', { chat }]]))
  }
  setTimeout(async () => {
    const { go, s, changed } = await import('./lib/lager.js'), press = label => document.querySelector(`[aria-label="${label}"]`)?.click()
    if (scenes[where]) go(...scenes[where]); s.way = ''; changed()
    await wait(120)
    if (where === 'svar') (await import('./vyer/chatt.js')).ask(QA[0][0])
    if (extra === 'lage') document.querySelector('header button:nth-of-type(2)').click()
    if (extra === 'meny') press('Öppna menyn')
    if (where === 'dator' && extra) { pc = extra; version++ }
    if (where === 'rost') { tell('hor', { text: 'Förklara svarta hål som om jag vore tolv.', slut: true }) }
    if (extra === 'paus') setTimeout(() => press('Pausa'), 2500)
    if (extra === 'at') { s.drafts.kassan = '@'; changed() }
    if (extra === 'skriv') { s.drafts[where === 'chatt' ? 'ny' : where] = 'Kan du titta på det här'; changed() }
  }, 60)
  const others = {
    start: () => ({ paired: true, saved: JSON.stringify(saved) }), http: async more => ({ status: 200, text: JSON.stringify(await http(more)) }), strom,
    rost({ do: what, id: line }) {
      if (what === 'sag') setTimeout(async () => { tell('sager', { id: line }); for (let i = 0; i < 30; i++) { tell('niva', { v: Math.random() }); await wait(90) } tell('niva', { v: 0 }); if (extra !== 'paus') tell('sagt', { id: line }) }, 60)
      return {}
    }
  }
  return (what, data = {}) => Promise.resolve(others[what]?.(data) ?? null)
}
