import Foundation

/// Påhittat innehåll för skärmbilder och prov: -demo -vy <namn>, och -stilla för linjer i vila.
struct Demo: Service {
    enum Page: String, CaseIterable { case valkommen, parkoppla, ny, svep, tanker, soker, chatt, foljdfraga, skriver, bild, kodsvar, bottar, bot, sover, skapa, botinfo, djup, on, kontakt, chattar }

    let page: Page

    nonisolated(unsafe) static var page: Page? = {
        let words = ProcessInfo.processInfo.arguments
        guard words.contains("-demo") else { return nil }
        guard let at = words.firstIndex(of: "-vy"), at + 1 < words.count else { return .valkommen }
        return Page(rawValue: words[at + 1]) ?? .valkommen
    }()

    /// Rundturen visar alla sidor i en enda start, för byggets bilder. Appen skriver sidans namn i Documents/vy.txt
    /// när den har kommit till ro och går vidare när filen är borta.
    @MainActor static func tour(_ show: () -> Void) async {
        guard page != nil, ProcessInfo.processInfo.arguments.contains("-rundtur") else { return }
        let sign = URL(fileURLWithPath: NSHomeDirectory() + "/Documents/vy.txt")
        for next in Page.allCases where next != .on {
            page = next
            show()
            // Där ska det synas att orden, lyktan och djuren skrivs, så bilderna börjar direkt.
            try? await Task.sleep(for: .seconds(next == .soker || next == .bottar ? 0.4 : 5))
            try? Data(next.rawValue.utf8).write(to: sign, options: .atomic)
            while FileManager.default.fileExists(atPath: sign.path), !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        }
        try? Data("slut".utf8).write(to: sign, options: .atomic)
    }

    static let still = ProcessInfo.processInfo.arguments.contains("-stilla")

    /// Skriver ner hur länge starten tog och hur mycket av tiden som var appens eget arbete, för bygget.
    static func note() {
        let words = ProcessInfo.processInfo.arguments
        guard page != nil, let at = words.firstIndex(of: "-start"), at + 1 < words.count, let start = Double(words[at + 1]) else { return }
        let text = String(format: "%.0f s, varav appens eget arbete %.1f s", Date.now.timeIntervalSince1970 - start, Double(clock()) / Double(CLOCKS_PER_SEC))
        try? Data(text.utf8).write(to: URL(fileURLWithPath: NSHomeDirectory() + "/Documents/start.txt"))
    }

    static let chords = """
    De här ligger nära varandra. Ringfingret och lillfingret står kvar på tredje bandet hela tiden.

    | | |
    |---|---|
    | G | 320033 |
    | Em7 | 022033 |
    | Cadd9 | x32033 |
    | Dsus4 | xx0233 |

    Börja med två slag per ackord och öka tempot när bytena sitter.
    """

    static let code = """
    Här är en funktion som flyttar ett ackord ett visst antal halvtoner.

    ```python
    TONER = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "H"]

    def flytta(ackord: str, steg: int) -> str:
        ton = ackord[:2] if ackord[1:2] == "#" else ackord[:1]
        rest = ackord[len(ton):]
        return TONER[(TONER.index(ton) + steg) % 12] + rest
    ```

    `flytta("Em7", 3)` ger **Gm7**.
    """

    private static func hours(_ n: Double) -> Date { .now.addingTimeInterval(-n * 3600) }

    static let list = Overview(chats: [
        Chat(id: "ackord", title: "Lätta gitarrackord", mode: .chat, updated: .now),
        Chat(id: "tonart", title: "Funktion som byter tonart", mode: .chat, updated: .now.addingTimeInterval(-60)),
        Chat(id: "blad", title: "Gula blad", mode: .chat, updated: hours(27)),
        Chat(id: "resan", title: "Packlista till resan", mode: .chat, updated: hours(72)),
        Chat(id: "himlen", title: "Varför himlen är blå", mode: .chat, updated: hours(96)),
        Chat(id: "middag", title: "Veckans middagar", mode: .chat, updated: hours(120))
    ], brains: [Brain(id: "moln", name: "Claude", place: "Molnet", ready: true), Brain(id: "dator", name: "Qwen3.5-9B", place: "Din dator", ready: false)], brain: "moln", bots: [
        Bot(id: "vera", name: "Vera", role: "Forskaren", figure: "uggla", on: true, when: "", state: .working, line: "Läser example.com om värmepumpar", at: .now),
        Bot(id: "rut", name: "Rut", role: "Morgonbrevet", figure: "hare", on: true, when: "Vardagar 07.30 och 18.00", days: [1, 2, 3, 4, 5], times: ["07.30", "18.00"], next: tomorrow.addingTimeInterval(-8.5 * 3600), state: .done, line: "Mulet och två grader. Tågen går som de ska.", at: hours(3)),
        Bot(id: "sixten", name: "Sixten", role: "Fyndaren", figure: "rav", on: true, when: "Varje dag 12.00", days: [1, 2, 3, 4, 5, 6, 7], times: ["12.00"], next: tomorrow.addingTimeInterval(-4 * 3600), state: .asking, line: "Rom för 890 kr i mars. Ska jag hålla koll?", at: hours(5)),
        Bot(id: "ivar", name: "Ivar", role: "Läxförhöret", figure: "snigel", on: true, when: "Vardagar 16.00", days: [1, 2, 3, 4, 5], times: ["16.00"], next: tomorrow, state: .waiting, line: "Nio av tio rätt!", at: hours(26), dream: dream),
        Bot(id: "alva", name: "Alva", role: "Vardagshjälpen", figure: "katt", on: true, when: "", state: .dreaming, line: "Skjortan är struken.", at: hours(4))
    ])

    private static var tomorrow: Date { Calendar.current.date(bySettingHour: 16, minute: 0, second: 0, of: .now.addingTimeInterval(86_400)) ?? .now }

    private static let dream = Dream(text: "Jag drömde om en trappa av glosor. För varje rätt svar blev det ett steg till, och längst upp stod en skål med jordgubbar.", at: hours(2), kept: 2, dropped: 1)

    static let draft = BotDraft(name: "Majken", role: "Middagskocken", figure: "bi", job: "Du föreslår tre enkla middagar i veckan och skriver en inköpslista till dem. Välj rätter som går att laga på en halvtimme, och ta inte samma rätt två veckor i rad.", days: [1, 3, 5], times: ["18.00"], remembers: "Vad du redan har lagat", asks: "Innan den ändrar listan", drive: 1)

    static let detail = BotDetail(bot: { var bot = list.bots![1]; bot.dream = Dream(text: "Jag drömde om ett tåg som gick hela vägen till månen, och det var i tid.", at: hours(6), kept: 3, dropped: 1); return bot }(), draft: BotDraft(name: "Rut", role: "Morgonbrevet", figure: "hare", job: "Du skriver ett kort morgonbrev med vädret, det senaste om rymden och om tågen strular.", days: [1, 2, 3, 4, 5], times: ["07.30", "18.00"], remembers: "Vad du bryr dig om", asks: "Innan den ändrar tiden", drive: 1), memory: [
        Memory(id: 1, text: "Vill inte ha sport.", at: hours(50)), Memory(id: 2, text: "Åker tåg till jobbet på tisdagar och torsdagar.", at: hours(40)), Memory(id: 3, text: "Gillar teleskop mer än raketer.", at: hours(20))
    ], plans: [Plan(id: 1, at: tomorrow, text: "Ta med passet till jobbet", asked: true), Plan(id: 2, at: tomorrow.addingTimeInterval(86_400), text: "Fråga hur intervjun gick", asked: false)])

    static let texts: [String: [Message]] = [
        "ackord": [Message(id: "f1", role: .du, text: "Ge mig fyra ackord som är lätta att växla mellan", at: hours(1)), Message(id: "s1", role: .nous, text: chords, at: hours(1), brain: "Claude")],
        "blad": [Message(id: "f3", role: .du, text: "Varför blir bladen gula?", at: hours(27), photos: ["blad"]),
                 Message(id: "s3", role: .nous, text: "Troligen för mycket vatten. De äldsta bladen gulnar först, och det är så det börjar.\n\nLåt jorden torka tre centimeter ner innan du vattnar igen, och ställ den ljusare.", at: hours(27), brain: "Claude",
                         sources: [Source(title: "Gula blad på krukväxter", url: "https://example.com/blad"), Source(title: "Vattna lagom", url: "https://example.org/vatten")])],
        "rut": [Message(id: "f4", role: .du, text: "Berätta vädret, nyheter om rymden och om tågen strular", at: hours(26)),
                Message(id: "s4", role: .nous, text: "Det gör jag. Du får det på en halv minut, varje vardag.", at: hours(26), brain: "Claude", notes: [Note(sort: "rutin", text: "Vardagar 07.30")]),
                Message(id: "f5", role: .du, text: "Hoppa över sport", at: hours(25)),
                Message(id: "s5", role: .nous, text: "Sport är struket.", at: hours(25), brain: "Claude", notes: [Note(sort: "minns", text: "Vill inte ha sport.")]),
                Message(id: "f6", role: .rutin, text: "Vardagar 07.30", at: hours(3)),
                Message(id: "s6", role: .nous, text: "**Mulet och två grader.** Det klarnar efter lunch.\n\nEtt nytt teleskop har skickat sina första bilder. Tågen går som de ska.", at: hours(3), brain: "Claude", sources: [Source(title: "Vädret i dag", url: "https://example.com/vader")])],
        "ivar": [Message(id: "f7", role: .rutin, text: "Vardagar 16.00", at: hours(27)),
                 Message(id: "s7", role: .nous, text: "Tio glosor i dag. Vad heter **jordgubbe** på spanska?", at: hours(27), brain: "Claude"),
                 Message(id: "f8", role: .du, text: "Fresa. Jag har prov på torsdag!", at: hours(26)),
                 Message(id: "s8", role: .nous, text: "Nio av tio rätt! Då tar vi de svåraste en gång till på onsdag, och på torsdag håller jag tummarna.", at: hours(26), brain: "Claude",
                         notes: [Note(sort: "minns", text: "Har prov i spanska på torsdag."), Note(sort: "återkommer", text: "tors 31 dec. 16.00: Fråga hur provet gick"), Note(sort: "påminner", text: "i morgon 19.00: Lägg fram pennor och miniräknare")])],
        "tonart": [Message(id: "f2", role: .du, text: "Skriv en funktion som byter tonart på ett ackord", at: hours(1)), Message(id: "s2", role: .nous, text: code, at: hours(1), brain: "Claude")]
    ]

    func overview() async throws -> Overview {
        if page == .kontakt { throw ServiceError.lost }
        return page == .valkommen || page == .parkoppla ? Overview(chats: [], brains: Self.list.brains, brain: "moln") : Self.list
    }

    func messages(_ chat: String) async throws -> [Message] { Self.texts[chat] ?? [] }
    func photo(_ id: String) async throws -> Data { throw ServiceError.lost }
    func stop(_ ask: String) async throws {}
    func delete(_ chat: String) async throws {}
    func rename(_ chat: String, _ title: String) async throws {}
    func choose(_ brain: String) async throws {}
    func search(_ text: String) async throws -> [Hit] { [] }
    func read(_ chat: String) async throws {}
    func bot(_ id: String) async throws -> BotDetail { Self.detail }
    func suggest(_ text: String, earlier: BotDraft?) async throws -> BotDraft { try await Task.sleep(for: .seconds(2)); return Self.draft }
    func save(_ id: String, _ draft: BotDraft) async throws {}
    func turn(_ id: String, on: Bool) async throws {}
    func run(_ id: String) async throws {}
    func deleteBot(_ id: String) async throws {}
    func forget(_ memory: Int) async throws {}
    func dream(_ id: String) async throws {}
    func cancel(_ plan: Int) async throws {}

    func ask(_ ask: Ask) -> AsyncThrowingStream<Numbered, Error> {
        AsyncThrowingStream { out in
            let work = Task {
                func say(_ n: Int, _ event: TurnEvent, after: Double = 0) async {
                    try? await Task.sleep(for: .seconds(after))
                    out.yield(Numbered(number: n, event: event))
                }
                // Skärmbilderna stannar i läget de ska visa.
                if page == .tanker || page == .foljdfraga {
                    if page == .tanker { await say(1, .title("Vers i G-dur")) }
                    await say(2, .thinking)
                    return
                }
                if page == .djup {
                    await say(1, .title("Värmepump till villan"))
                    await say(2, .thinking)
                    let rows = [("Läser forskning", "Klar, 6 sidor", true), ("Jämför priser", "Söker: pris luft-vatten 2026", false), ("Kollar vad ägare säger", "Läser example.org", false), ("Dubbelkollar siffror", "Börjar", false)]
                    for (n, row) in rows.enumerated() { await say(3 + n, .helper(Helper(id: n + 1, name: row.0, text: row.1, done: row.2)), after: 0.3) }
                    return
                }
                if page == .soker {
                    await say(1, .title("Låtar med fyra ackord"))
                    await say(2, .thinking)
                    // Så att bygget hinner fånga när lyktan och orden skrivs.
                    await say(3, .searching("Låtar med G, Em7, Cadd9, Dsus4"), after: 6)
                    return
                }
                await say(1, .thinking)
                var n = 2
                try? await Task.sleep(for: .seconds(3))
                let text = Self.chords
                for word in text.split(separator: " ", omittingEmptySubsequences: false) { await say(n, .text(word + " "), after: 0.03); n += 1 }
                await say(n, .done(Message(id: "s" + ask.id, role: .nous, text: text, at: .now, brain: "Claude")))
                out.finish()
            }
            out.onTermination = { _ in work.cancel() }
        }
    }
}
