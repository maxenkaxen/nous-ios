import Foundation
import Observation

/// Ett svar som är på väg.
struct Turn: Equatable {
    enum Stage: Equatable {
        /// Fingrarna möts. Bara när frågan är den första på skärmen.
        case touching
        case thinking
        case searching(String)
        /// Hjälpare undersöker varsin del av frågan.
        case diving
        case answering
    }

    var ask: Ask
    var stage: Stage
    var text = ""
    var helpers: [Helper] = []
    let since = Date.now
    /// Läget servern sa medan fingrarna möttes.
    var next: Stage?
    /// Linan bröts och appen försöker igen.
    var retrying = false
}

/// Något gick fel, i ord som går att visa.
struct Trouble: Error, Equatable { let text: String }

extension Turn {
    /// Vad som händer just nu, för låsskärmen och Dynamic Island.
    var doing: String {
        switch stage {
        case .touching, .thinking: "Tänker"
        case .searching(let what): what.isEmpty ? "Söker på nätet" : what.hasPrefix("Läser") ? what : "Söker: " + what
        case .diving: "Djupdyker med \(helpers.count) hjälpare"
        case .answering: "Skriver"
        }
    }
}

/// Allt som skärmarna visar. Pratar med servern genom `Service` och vet inget om hur det ritas.
@MainActor @Observable
final class Store {
    private(set) var service: Service?
    private(set) var chats: [Chat] = []
    private(set) var brains: [Brain] = []
    private(set) var brain: String?
    /// Chatten på sidan Chatt, som är kvar medan man är hos bottarna. En ny chatt har ett nummer men finns inte i listan förrän första frågan skickats.
    private(set) var chatID: String
    /// Boten vars chatt är öppen. Nil betyder listan med alla bottar.
    private(set) var botID: String?
    private(set) var mode = Mode.chat
    private(set) var messages: [String: [Message]] = [:]
    private(set) var turns: [String: Turn] = [:]
    /// Frågor som inte kom fram, en per chatt.
    private(set) var lost: [String: Ask] = [:]
    /// Listan gick inte att hämta.
    private(set) var offline = false
    private(set) var notice: String?
    private(set) var unpaired = false
    /// Det man har börjat skriva, i varje chatt för sig.
    var drafts: [String: String] = [:]
    var files: [Attachment] = []
    private(set) var photos: [Photo] = []
    private(set) var hits: [Hit] = []
    private(set) var bots: [Bot] = []
    /// Falskt när appen inte syns. Då är ett nytt svar inte läst.
    @ObservationIgnored var visible = true

    @ObservationIgnored var onTouch: () -> Void = {}
    @ObservationIgnored var onChange: () -> Void = {}
    /// Läget ändrades i en chatt där ett svar är på väg, eller så blev det klart.
    @ObservationIgnored var onTurn: (String) -> Void = { _ in }
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
    /// Frågor som servern nekade, med filer och bilder kvar så att de går att skicka igen.
    @ObservationIgnored private var refused: [String: Ask] = [:]
    @ObservationIgnored private let shelf: Shelf
    @ObservationIgnored private let pace: Double
    @ObservationIgnored private let newID: () -> String

    /// `pace` gör väntetiderna kortare i proven.
    init(service: Service?, shelf: Shelf = Shelf(folder: FileManager.default.temporaryDirectory.appendingPathComponent("nous-bilder")), pace: Double = 1, newID: @escaping () -> String = { UUID().uuidString.lowercased() }) {
        self.service = service
        self.shelf = shelf
        self.pace = pace
        self.newID = newID
        chatID = newID()
    }

    /// Chatten eller boten på skärmen. Tom när listan med bottar visas.
    var current: String { mode == .chat ? chatID : botID ?? "" }
    var spot: Spot { mode == .chat ? .chat : bot == nil ? .bots : .bot }
    var draft: String {
        get { drafts[current] ?? "" }
        set { if !current.isEmpty { drafts[current] = newValue.isEmpty ? nil : newValue } }
    }
    /// Boten på skärmen. Nil i läget bot betyder listan med alla bottar.
    var bot: Bot? { mode == .bot ? bots.first { $0.id == botID } : nil }
    var chat: Chat? { chats.first { $0.id == current } }
    var shown: [Message] { messages[current] ?? [] }
    var turn: Turn? { turns[current] }
    var isEmpty: Bool { isEmpty(current) }
    func isEmpty(_ id: String) -> Bool { messages[id]?.isEmpty != false && turns[id] == nil }
    var chosen: Brain? { brains.first { $0.id == brain } ?? brains.first }
    enum Link: Equatable { case ok, retrying, lost }
    /// Kopplingen till servern, för sidhuvudet.
    var link: Link { turn?.retrying == true ? .retrying : offline ? .lost : .ok }
    var canSend: Bool { turn == nil && (!photos.isEmpty || !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
    /// Vad en chatt heter, eller boten i den.
    func title(_ id: String) -> String { bots.first { $0.id == id }?.name ?? chats.first { $0.id == id }?.title ?? "Nous" }
    /// Svaret på en rutin går inte att göra om härifrån.
    var canRedo: Bool { canRedo(current) }
    func canRedo(_ id: String) -> Bool { messages[id]?.last { $0.role != .nous }?.role == .du }

    func knows(_ id: String) -> Bool { bots.contains { $0.id == id } || chats.contains { $0.id == id } }

    // MARK: Listan

    func connect(_ service: Service?) {
        tasks.values.forEach { $0.cancel() }
        tasks = [:]
        turns = [:]
        lost = [:]
        refused = [:]
        unpaired = false
        offline = false
        self.service = service
    }

    /// Det som sparats på telefonen sedan sist, så att gamla chattar går att läsa utan nät.
    func restore(_ overview: Overview, _ saved: [String: [Message]]) {
        chats = overview.chats
        brains = overview.brains
        brain = overview.brain
        bots = overview.bots ?? []
        messages = saved
    }

    var overview: Overview { Overview(chats: chats, brains: brains, brain: brain, bots: bots) }

    func refresh() async {
        guard let service else { return }
        do {
            let new = try await service.overview()
            // En chatt vars första fråga är på väg finns kanske inte hos servern än.
            let waiting = chats.filter { chat in turns[chat.id] != nil && !new.chats.contains { $0.id == chat.id } }
            chats = waiting + new.chats
            brains = new.brains
            brain = new.brain
            bots = new.bots ?? []
            offline = false
            let known = Set(chats.map(\.id)).union(bots.map(\.id)).union([chatID])
            messages = messages.filter { known.contains($0.key) }
            onChange()
            for open in new.open ?? [] where turns[open.chat] == nil { join(open) }
        } catch { note(error) { self.offline = true } }
    }

    /// En ny, tom chatt.
    func startNew() {
        if !isEmpty(chatID) || lost[chatID] != nil { chatID = newID() }
        mode = .chat
        notice = nil
    }

    /// Till sidan med chatten, där man lämnade den, eller till listan med bottar.
    func go(_ spot: Spot) {
        switch spot {
        case .chat:
            mode = .chat
            if !shown.isEmpty { read(chatID) }
        case .bots: (mode, botID) = (.bot, nil)
        case .bot: return
        }
        notice = nil
    }

    func open(_ id: String) async { if enter(id) { await load(id) } }

    /// Byter chatt direkt. Falskt om den inte finns.
    @discardableResult
    func enter(_ id: String) -> Bool {
        if bots.contains(where: { $0.id == id }) { (mode, botID) = (.bot, id) } else if chats.contains(where: { $0.id == id }) { (mode, chatID) = (.chat, id) } else { return false }
        notice = nil
        return true
    }

    /// Hämtar det som har sagts i chatten.
    func load(_ id: String) async {
        guard let service, turns[id] == nil else { return }
        do {
            let new = try await service.messages(id)
            // Hann en fråga skickas medan listan hämtades gäller den.
            if turns[id] == nil { messages[id] = new; lost[id] = nil; onChange() }
            read(id)
        } catch { note(error) { if self.messages[id] == nil { self.offline = true } } }
    }

    func delete(_ id: String) async {
        guard let service else { return }
        do {
            try await service.delete(id)
            tasks.removeValue(forKey: id)?.cancel()
            turns[id] = nil
            lost[id] = nil
            messages[id] = nil
            chats.removeAll { $0.id == id }
            drafts[id] = nil
            if chatID == id { chatID = newID() }
            onChange()
        } catch { note(error) { self.notice = "Chatten gick inte att ta bort. Försök igen." } }
    }

    func rename(_ id: String, _ title: String) async {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let service, !title.isEmpty else { return }
        do {
            try await service.rename(id, title)
            setTitle(id, title)
            onChange()
        } catch { note(error) { self.notice = "Namnet gick inte att ändra. Försök igen." } }
    }

    func choose(_ id: String) async {
        guard let service, id != brain else { return }
        let before = brain
        brain = id
        do { try await service.choose(id) } catch { note(error) { self.brain = before; self.notice = "Det gick inte att byta. Försök igen." } }
    }

    func clearNotice() { notice = nil }

    /// Säger till servern att chatten är läst, så att notisen försvinner och boten slutar vilja något.
    func read(_ id: String) {
        guard let service, visible, id == current else { return }
        Task {
            try? await service.read(id)
            if let at = bots.firstIndex(where: { $0.id == id }), bots[at].state == .done { bots[at].state = bots[at].next == nil ? .resting : .waiting }
        }
    }

    // MARK: Bottarna

    func suggest(_ text: String, earlier: BotDraft?) async -> Result<BotDraft, Trouble> {
        guard let service else { return .failure(Trouble(text: "Nous är inte ihopkopplad med servern.")) }
        do { return .success(try await service.suggest(text, earlier: earlier)) } catch { return .failure(trouble(error, "Det gick inte att nå servern. Försök igen.")) }
    }

    /// Skapar boten och öppnar den. Ger det som gick fel, eller nil.
    func create(_ draft: BotDraft) async -> Trouble? {
        guard let service else { return nil }
        let id = newID()
        do {
            try await service.save(id, draft)
            await refresh()
            await open(id)
            return nil
        } catch { return trouble(error, "Boten gick inte att skapa. Försök igen.") }
    }

    func detail(_ id: String) async -> BotDetail? {
        guard let service else { return nil }
        do { return try await service.bot(id) } catch { note(error) { self.notice = "Boten gick inte att hämta. Försök igen." }; return nil }
    }

    /// En ändring av en bot. Sant när den gick igenom.
    @discardableResult
    func adjust(_ change: (Service) async throws -> Void) async -> Bool {
        guard let service else { return false }
        do {
            try await change(service)
            await refresh()
            return true
        } catch { note(error) { self.notice = "Det gick inte att ändra. Försök igen." }; return false }
    }

    func deleteBot(_ id: String) async -> Bool {
        guard await adjust({ try await $0.deleteBot(id) }) else { return false }
        tasks.removeValue(forKey: id)?.cancel()
        turns[id] = nil
        lost[id] = nil
        messages[id] = nil
        drafts[id] = nil
        if botID == id { botID = nil }
        onTurn(id)
        onChange()
        return true
    }

    private func trouble(_ error: Error, _ otherwise: String) -> Trouble {
        if case .refused(let why) = error as? ServiceError { return Trouble(text: why) }
        if error as? ServiceError == .unpaired { unpaired = true }
        return Trouble(text: otherwise)
    }

    /// Hakar på ett svar som pågår på servern: en rutin, eller en fråga från innan appen startade om.
    private func join(_ open: Overview.Open) {
        let mode = bots.contains { $0.id == open.chat } ? Mode.bot : chats.first { $0.id == open.chat }?.mode ?? .chat
        begin(Ask(id: open.id, chat: open.chat, text: "", mode: mode, join: true), touching: false)
    }

    /// Hämtar chatten på nytt efter ett svar som appen bara hakade på.
    private func reload(_ id: String) async {
        if let service, let new = try? await service.messages(id), turns[id] == nil { messages[id] = new; lost[id] = nil; onChange() }
        await refresh()
        read(id)
    }

    func attach(_ file: Attachment) {
        guard files.reduce(file.text.utf8.count, { $0 + $1.text.utf8.count }) <= Attachment.limit else { return tell("Filen är för stor. Tillsammans får filerna vara högst 200 kB text.") }
        files.removeAll { $0.name == file.name }
        files.append(file)
    }

    /// Lägger en bild i skrivfältet.
    func attach(_ picture: Data) {
        guard photos.count < Photo.most else { return tell("Det går att skicka högst \(Photo.most) bilder åt gången.") }
        photos.append(Photo(id: newID(), data: picture))
    }

    func remove(_ photo: Photo) { photos.removeAll { $0.id == photo.id } }

    /// Bilden i ett meddelande, från telefonen eller från servern.
    func photo(_ id: String) async -> Data? {
        if let data = shelf.load(id) { return data }
        guard let service, let data = try? await service.photo(id) else { return nil }
        shelf.save(id, data)
        return data
    }

    /// Glömmer bilderna på telefonen.
    func clearPhotos() { shelf.clear() }

    func tell(_ text: String) { notice = text }

    /// Chattar vars rubrik eller innehåll passar. Rubrikerna visas direkt, innehållet när servern har svarat.
    func found(_ text: String) -> [Chat] {
        let ids = Set(hits.map(\.id))
        return chats.filter { chat in
            chat.title.localizedCaseInsensitiveContains(text) || ids.contains(chat.id) || messages[chat.id]?.contains { $0.text.localizedCaseInsensitiveContains(text) } == true
        }
    }

    func search(_ text: String) async {
        hits = []
        guard let service, text.count > 1 else { return }
        // Vänta tills man slutat skriva.
        try? await Task.sleep(for: .seconds(0.3 * pace))
        guard !Task.isCancelled, let new = try? await service.search(text), !Task.isCancelled else { return }
        hits = new
    }

    // MARK: Frågor

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend, service != nil, mode != .bot || bot != nil else { return }
        draft = ""
        notice = nil
        let first = isEmpty, ask = Ask(id: newID(), chat: current, text: text, mode: mode, files: files.isEmpty ? nil : files, photos: photos.isEmpty ? nil : photos)
        messages[current, default: []].append(Message(id: ask.id, role: .du, text: text, at: .now, files: files.isEmpty ? nil : files.map(\.name), photos: photos.isEmpty ? nil : photos.map(\.id)))
        for photo in photos { shelf.save(photo.id, photo.data) }
        files = []
        photos = []
        if chat == nil, mode != .bot { chats.insert(Chat(id: current, title: text.isEmpty ? "Bild" : String(text.prefix(40)), mode: mode, updated: .now), at: 0) }
        lost[current] = nil
        begin(ask, touching: first && mode != .bot)
    }

    /// Svarar på samma fråga en gång till.
    func redo() {
        guard turn == nil, canRedo, service != nil, let at = shown.lastIndex(where: { $0.role == .du }) else { return }
        let question = shown[at]
        messages[current]?.removeSubrange((at + 1)...)
        // Kom frågan aldrig fram skickas den på nytt i stället.
        if let ask = lost.removeValue(forKey: current) { return begin(ask, touching: false) }
        // En nekad fråga har servern aldrig sparat, så då följer filerna och bilderna med igen.
        let old = refused.removeValue(forKey: question.id)
        begin(Ask(id: newID(), chat: current, text: question.text, mode: mode, redo: question.id, files: old?.files, photos: old?.photos), touching: false)
    }

    func stop() {
        guard let turn, let service else { return }
        let id = turn.ask.chat
        Task {
            do { try await service.stop(turn.ask.id) } catch {}
            // Servern avslutar själv strömmen. Hör den inte av sig slutar appen att vänta.
            try? await Task.sleep(for: .seconds(2 * pace))
            guard turns[id]?.ask.id == turn.ask.id else { return }
            tasks.removeValue(forKey: id)?.cancel()
            finish(id, Message(id: newID(), role: .nous, text: turns[id]?.text ?? "", at: .now, stopped: true))
        }
    }

    private func begin(_ ask: Ask, touching: Bool) {
        var ask = ask
        ask.after = 0
        turns[ask.chat] = Turn(ask: ask, stage: touching ? .touching : .thinking)
        tasks[ask.chat] = Task { await run(ask) }
        onTurn(ask.chat)
        guard touching else { return }
        Task {
            try? await Task.sleep(for: .seconds(0.45 * pace))
            if turns[ask.chat]?.ask.id == ask.id, turns[ask.chat]?.stage == .touching { onTouch() }
            try? await Task.sleep(for: .seconds(0.2 * pace))
            if var turn = turns[ask.chat], turn.ask.id == ask.id, turn.stage == .touching {
                turn.stage = turn.next ?? .thinking
                turns[ask.chat] = turn
                onTurn(ask.chat)
            }
        }
    }

    private func run(_ first: Ask) async {
        var ask = first, tries = 0
        while let service, !Task.isCancelled {
            do {
                for try await row in service.ask(ask) {
                    guard turns[ask.chat]?.ask.id == ask.id else { return }
                    // Efter ett avbrott kan servern upprepa sig.
                    guard row.number > ask.after else { continue }
                    ask.after = row.number
                    // Nu har servern frågan. Efter ett avbrott behöver inte bilderna skickas en gång till.
                    (ask.files, ask.photos) = (nil, nil)
                    tries = 0
                    offline = false
                    if turns[ask.chat]?.retrying == true { turns[ask.chat]?.retrying = false }
                    if apply(row.event, ask) { return }
                }
                throw ServiceError.lost
            } catch {
                guard !Task.isCancelled, turns[ask.chat]?.ask.id == ask.id else { return }
                switch error as? ServiceError {
                case .unpaired:
                    giveUp(ask)
                    unpaired = true
                    return
                case .refused where ask.join == true:
                    turns[ask.chat] = nil
                    tasks[ask.chat] = nil
                    onTurn(ask.chat)
                    return await reload(ask.chat)
                case .refused(let why):
                    if ask.after == 0 { refused[ask.redo ?? ask.id] = ask }
                    return finish(ask.chat, Message(id: newID(), role: .nous, text: turns[ask.chat]?.text ?? "", at: .now, fault: why))
                default:
                    tries += 1
                    if tries > 5 { offline = true; return giveUp(ask) }
                    turns[ask.chat]?.retrying = true
                    try? await Task.sleep(for: .seconds(min(8, 0.5 * pow(2, Double(tries - 1))) * pace))
                }
            }
        }
    }

    /// Sant när svaret är klart.
    private func apply(_ event: TurnEvent, _ ask: Ask) -> Bool {
        let id = ask.chat
        switch event {
        case .title(let title): setTitle(id, title)
        case .thinking: move(id, .thinking)
        case .searching(let what): move(id, .searching(what))
        case .helper(let helper):
            if let at = turns[id]?.helpers.firstIndex(where: { $0.id == helper.id }) { turns[id]?.helpers[at] = helper } else { turns[id]?.helpers.append(helper) }
            // När den sista är klar samlar Nous ihop det de kom fram till.
            move(id, turns[id]?.helpers.allSatisfy(\.done) == true ? .thinking : .diving)
        case .text(let part):
            // Texten visas direkt, även om fingrarna inte har mötts än.
            turns[id]?.text += part
            if turns[id]?.stage != .answering { turns[id]?.stage = .answering; onTurn(id) }
        case .done(let message):
            finish(id, message)
            return true
        case .failed(let why):
            finish(id, Message(id: newID(), role: .nous, text: turns[id]?.text ?? "", at: .now, fault: why))
            return true
        }
        return false
    }

    private func move(_ id: String, _ stage: Turn.Stage) {
        if turns[id]?.stage == .touching { turns[id]?.next = stage } else { turns[id]?.stage = stage }
        onTurn(id)
    }

    private func finish(_ id: String, _ message: Message) {
        let joined = turns[id]?.ask.join == true
        turns[id] = nil
        tasks[id] = nil
        if messages[id]?.contains(where: { $0.id == message.id }) != true { messages[id, default: []].append(message) }
        if let at = chats.firstIndex(where: { $0.id == id }) {
            var chat = chats.remove(at: at)
            chat.updated = message.at
            chats.insert(chat, at: 0)
        }
        onChange()
        onTurn(id)
        if joined { Task { await reload(id) } } else {
            read(id)
            // Boten kan ha ändrat sin rutin, och listan ska visa det den sa.
            if bots.contains(where: { $0.id == id }) { Task { await refresh() } }
        }
    }

    private func giveUp(_ ask: Ask) {
        turns[ask.chat] = nil
        tasks[ask.chat] = nil
        // Ett svar som appen bara följde går inte att skicka igen.
        if ask.join != true { lost[ask.chat] = ask }
        onTurn(ask.chat)
    }

    private func setTitle(_ id: String, _ title: String) {
        guard !title.isEmpty, let at = chats.firstIndex(where: { $0.id == id }) else { return }
        chats[at].title = title
    }

    private func note(_ error: Error, _ otherwise: () -> Void) {
        switch error as? ServiceError {
        case .unpaired: unpaired = true
        case .refused(let why): notice = why
        default: if !(error is CancellationError) { otherwise() }
        }
    }
}
