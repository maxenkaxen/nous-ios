import Observation
import SwiftUI

/// Startar appen, sparar på telefonen och sköter parkopplingen.
@MainActor @Observable
final class AppModel {
    enum Page { case welcome, pair, chat }

    let store: Store
    private(set) var page: Page
    private(set) var pairing = false
    private(set) var pairingFault: String?
    var drawer = false
    /// En länk som öppnades från webbläsaren.
    var link = ""

    @ObservationIgnored private let archive: Archive?

    init() {
        if let demo = Demo.page {
            archive = nil
            let service = Demo(page: demo)
            store = Store(service: service, shelf: .init(folder: .temporaryDirectory.appending(path: "demo")))
            page = demo == .valkommen ? .welcome : demo == .parkoppla ? .pair : .chat
            show(demo)
        } else {
            let archive = Archive(folder: .applicationSupportDirectory), service = Keys.load()
            self.archive = archive
            store = Store(service: service, shelf: Shelf(folder: .cachesDirectory.appending(path: "bilder")))
            page = service == nil ? .welcome : .chat
            if service != nil, let saved = archive.load() { store.restore(saved.overview, saved.messages) }
            store.onChange = { [weak store] in
                guard let store else { return }
                archive.save(store.overview, store.messages)
            }
        }
        store.onTouch = { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    }

    func start() { page = store.service == nil ? .pair : .chat }

    func open(_ url: URL) {
        guard Demo.page == nil, url.scheme == "nous" else { return }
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

    func cancelPairing() { pairingFault = nil; page = store.service == nil ? .welcome : .chat }

    /// Glömmer servern och allt som sparats på telefonen. Chattarna finns kvar på servern.
    func disconnect() {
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
            case .kod: store.startNew(.kod)
            case .kodsvar: await store.open("tonart")
            default: break
            }
        }
    }

    private func ask(_ text: String) {
        store.draft = text
        store.send()
    }
}
