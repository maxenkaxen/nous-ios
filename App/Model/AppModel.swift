import Observation
import SwiftUI

extension String: @retroactive Identifiable { public var id: String { self } }

/// Startar appen, sparar på telefonen och sköter parkopplingen.
@MainActor @Observable
final class AppModel {
    enum Page { case welcome, pair, chat }

    let store: Store
    let pager: Pager
    private(set) var page: Page
    private(set) var pairing = false
    private(set) var pairingFault: String?
    var drawer = false
    /// Sidan där man skapar en bot.
    var making = false
    /// Boten vars egen sida visas.
    var looking: String?
    /// En länk som öppnades från webbläsaren.
    var link = ""

    @ObservationIgnored private let archive: Archive?

    init() {
        if let demo = Demo.page {
            archive = nil
            let service = Demo(page: demo)
            store = Store(service: service, shelf: .init(folder: .temporaryDirectory.appending(path: "demo")))
            pager = Pager(store: store)
            page = demo == .valkommen ? .welcome : demo == .parkoppla ? .pair : .chat
            show(demo)
        } else {
            let archive = Archive(folder: .applicationSupportDirectory), service = Keys.load()
            self.archive = archive
            store = Store(service: service, shelf: Shelf(folder: .cachesDirectory.appending(path: "bilder")))
            pager = Pager(store: store)
            page = service == nil ? .welcome : .chat
            if service != nil, let saved = archive.load() { store.restore(saved.overview, saved.messages) }
            store.onChange = { [weak store] in
                guard let store else { return }
                archive.save(store.overview, store.messages)
            }
        }
        if Demo.page == nil {
            store.onTurn = { [weak store] id in if let store { Island.shared.follow(id, in: store) } }
            AppDelegate.open = { [weak self] in self?.open($0) }
        }
        store.onTouch = { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    }

    func start() { page = store.service == nil ? .pair : .chat }

    func open(_ url: URL) {
        guard Demo.page == nil, url.scheme == "nous" else { return }
        if let chat = ChatLink(url) {
            guard page == .chat else { return }
            (drawer, making, looking) = (false, false, nil)
            Task {
                // En bot som nyss skapades någon annanstans kan saknas i telefonens kopia.
                if !store.knows(chat.id) { await store.refresh() }
                await store.open(chat.id)
            }
            return
        }
        link = url.absoluteString
        page = .pair
    }

    func pair() async {
        guard !pairing else { return }
        guard Demo.page == nil else { page = .chat; return }
        guard let link = PairingLink(link) else { pairingFault = "Länken ser inte rätt ut. Kopiera hela, med koden på slutet."; return }
        pairing = true
        pairingFault = nil
        defer { pairing = false }
        do {
            let service = try await HTTPService.pair(link)
            guard Keys.save(service) else { pairingFault = "Telefonen kunde inte spara nyckeln. Försök igen."; return }
            archive?.clear()
            store.clearPhotos()
            store.restore(Overview(chats: [], brains: [], brain: nil), [:])
            store.connect(service)
            store.startNew()
            self.link = ""
            page = .chat
            await store.refresh()
        } catch ServiceError.refused(let why) {
            pairingFault = why
        } catch {
            pairingFault = "Servern svarar inte. Kolla att telefonen har internet och att Tailscale är på."
        }
    }

    /// Servern känner inte igen telefonen längre. Gamla chattar ligger kvar och går att läsa.
    func pairAgain() {
        drawer = false
        pairingFault = "Servern känner inte igen telefonen längre. Koppla ihop den igen."
        page = .pair
    }

    /// Appen syns, eller inte. Ett svar är läst först när appen syns.
    func visible(_ on: Bool) {
        store.visible = on
        guard on, Demo.page == nil, page == .chat else { return }
        Island.shared.arrived(store)
        store.read(store.current)
    }

    func cancelPairing() { pairingFault = nil; page = store.service == nil ? .welcome : .chat }

    /// Glömmer servern och allt som sparats på telefonen. Chattarna finns kvar på servern.
    func disconnect() {
        Island.shared.clear()
        Keys.clear()
        archive?.clear()
        store.clearPhotos()
        store.connect(nil)
        store.restore(Overview(chats: [], brains: [], brain: nil), [:])
        store.startNew()
        drawer = false
        page = .welcome
    }

    private func show(_ demo: Demo.Page) {
        guard page == .chat else { return }
        if demo != .kontakt { store.restore(Demo.list, Demo.texts) }
        Task {
            switch demo {
            case .tanker: ask("Skriv en vers som passar till G, Em7, Cadd9 och Dsus4")
            case .soker: ask("Finns det en känd låt som går G, Em7, Cadd9, Dsus4?")
            case .bild:
                let picture = Demo.picture()
                Shelf(folder: .temporaryDirectory.appending(path: "demo")).save("blad", picture)
                await store.open("blad")
                store.attach(picture)
                store.draft = "Och den här då?"
            case .chatt, .chattar:
                await store.open("ackord")
                drawer = demo == .chattar
            case .foljdfraga:
                await store.open("ackord")
                ask("Skriv en vers till dem")
            case .skriver: store.draft = "Ge mig fyra ackord som är lätta"
            case .kodsvar: await store.open("tonart")
            case .svep:
                // Halvvägs mellan sidorna.
                try? await Task.sleep(for: .seconds(1))
                pager.drag(-pager.width * 0.45)
            case .bottar: store.go(.bots)
            case .bot: await store.open("rut")
            case .sover: await store.open("ivar")
            case .skapa:
                store.go(.bots)
                making = true
            case .botinfo:
                await store.open("rut")
                looking = "rut"
            case .djup: ask("Djupdyk: vilken värmepump passar ett hus från 1970?")
            case .on: Island.shared.demo()
            default: break
            }
        }
    }

    private func ask(_ text: String) {
        store.draft = text
        store.send()
    }
}
