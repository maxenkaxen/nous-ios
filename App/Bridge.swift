import SafariServices
import UIKit
import WebKit

/// Allt som sidorna inte kan göra själva. De frågar med ett ord och får ett svar, och appen berättar saker åt andra hållet.
/// Orden står i `web/lib/brygga.js`.
@MainActor
final class Bridge: NSObject, WKScriptMessageHandlerWithReply {
    static let shared = Bridge()

    weak var screen: Screen?
    private lazy var voice = Voice { [weak self] what, data in self?.tell(what, data) }
    private lazy var sheets = Sheets { [weak self] in self?.screen }
    private var streams: [String: Task<Server.Reply, Never>] = [:]
    private var pairing: Task<Void, Never>?
    /// Chatten från en notis. Den väntar här tills sidan har hört den.
    private var early: String?
    /// Dörren som en genväg öppnade. Den väntar också tills appen är framme, för först då kan tangentbordet komma upp och örat lyssna.
    private var door: Door?
    private var passing: Task<Void, Never>?
    /// Sant när sidan har frågat vad den ska visa. iOS stänger den ofta i bakgrunden, och då gäller det först när den har börjat om.
    private var ready = false

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.protocol == "app", let body = message.body as? [String: Any], let what = body["what"] as? String else { return (nil, "Nej") }
        // Vart man är på väg får bara sidan som visas veta. En annan som läses in samtidigt skulle ta det ifrån den.
        if what == "start", let screen, message.webView !== screen.web { return (["paired": false], nil) }
        return (await answer(what, body) ?? NSNull(), nil)
    }

    func answer(_ what: String, _ body: [String: Any]) async -> Any? {
        func text(_ key: String) -> String { body[key] as? String ?? "" }
        switch what {
        case "start":
            await pairing?.value
            ready = true
            var first: [String: Any] = ["paired": Keys.load() != nil, "bak": UIApplication.shared.applicationState == .background]
            first["saved"] = Shelf.load("lager")
            first["har"] = Shelf.load("har")
            first["chat"] = early
            early = nil
            if front, let door { first["ga"] = door.rawValue; self.door = nil }
            return first
        case "http":
            let reply = await Keys.load()?.http(text("way"), text("path"), body["body"] as? String) ?? Server.Reply(status: 401, text: "")
            return ["status": reply.status, "text": reply.text]
        case "strom":
            let id = text("id"), path = text("path"), ask = body["body"] as? String
            let work = Task { @MainActor in
                await Keys.load()?.stream(path, ask) { row in await self.say("rader", ["id": id, "text": row]) } ?? Server.Reply(status: 401, text: "")
            }
            streams[id] = work
            let reply = await work.value
            streams[id] = nil
            return ["status": reply.status, "text": reply.text]
        case "sluta": streams[text("id")]?.cancel()
        case "spara": Shelf.save(text("name"), text("text"))
        case "kopiera": UIPasteboard.general.string = text("text")
        case "kann": Touch.feel(text("kind"))
        case "oppna":
            guard let url = URL(string: text("url")), ["http", "https"].contains(url.scheme) else { return nil }
            screen?.top.present(SFSafariViewController(url: url), animated: true)
        case "oppnaapp":
            // Öppnar den andra AI:ns app om den finns, annars webbläsaren. Bara de här två.
            guard let url = URL(string: text("url")), url.scheme == "https", ["claude.ai", "gemini.google.com"].contains(url.host()) else { return nil }
            await UIApplication.shared.open(url)
        case "bifoga": return await sheets.attach()
        case "meny":
            let items = (body["items"] as? [[String: Any]] ?? []).map { Sheets.Item(text: $0["text"] as? String ?? "", danger: $0["danger"] as? Bool ?? false) }
            return await sheets.menu(text("title"), items)
        case "mejl": return await sheets.mail(to: body["to"] as? [String] ?? [], subject: text("subject"), body: text("body"))
        case "kalender":
            guard let start = body["start"] as? Double, let end = body["end"] as? Double else { return nil }
            return await sheets.event(text("title"), start: Date(timeIntervalSince1970: start / 1000), end: Date(timeIntervalSince1970: end / 1000), place: text("place"), notes: text("notes"))
        case "folj": Island.shared.follow(text("chat"), title: text("title"), figure: text("figure"), color: text("color"), doing: text("doing"))
        case "klar": Island.shared.remove(text("chat"))
        case "pagar": Island.shared.keep(only: Set(body["chats"] as? [String] ?? []))
        case "plats": return await Place.shared.name()
        case "rost": return await voice.answer(text("do"), id: text("id"), text: text("text"), voice: body["voice"] as? String)
        default: break
        }
        return nil
    }

    /// Berättar något för sidan och väntar tills den har hört det, så att raderna i ett svar aldrig byter plats. Falskt om ingen hörde.
    @discardableResult private func say(_ what: String, _ data: [String: Any]) async -> Bool {
        do {
            return try await screen?.web.callAsyncJavaScript("return window.hugin?.(what, data) === true", arguments: ["what": what, "data": data], contentWorld: .page) as? Bool ?? false
        } catch {
            // Blev det fel på sidan hann den ändå höra.
            return (error as? WKError)?.code == .javaScriptExceptionOccurred
        }
    }

    func tell(_ what: String, _ data: [String: Any] = [:]) { Task { await say(what, data) } }

    func visible(_ on: Bool) {
        if on { Notices.clear() }
        voice.visible(on)
        tell(on ? "fram" : "bak")
        if on { pass() }
    }

    /// Scenen vet att den är framme före appen, så det är den som får svara.
    private var front: Bool { screen?.viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive }

    /// Sidan läses in, från början eller för att iOS stängde den i bakgrunden. Det den höll igång är borta, och mikrofonen får aldrig vara på utan att det syns.
    func restarts() {
        ready = false
        voice.end()
        for work in streams.values { work.cancel() }
    }

    /// En genväg från ikonen, låsskärmen, kontrollerna eller Siri.
    func enter(_ to: Door) {
        door = to
        pass()
    }

    /// Sidan får veta vart den ska, och det sägs om tills den har hört det. Den kan vara på väg att börja om, och appen på väg fram.
    private func pass() {
        guard passing == nil else { return }
        passing = Task {
            defer { passing = nil }
            while early != nil || door != nil, UIApplication.shared.applicationState != .background {
                if ready, let chat = early, await say("chatt", ["chat": chat]), early == chat { early = nil }
                if ready, front, let to = door, await say("ga", ["to": to.rawValue]), door == to { door = nil }
                if early != nil || door != nil { try? await Task.sleep(for: .milliseconds(150)) }
            }
        }
    }

    /// För testerna: vad som väntar och varför.
    var waiting: String { "redo \(ready), framme \(front), dörr \(door?.rawValue ?? "ingen"), chatt \(early == nil ? "ingen" : "väntar")" }

    /// En länk från en notis, Dynamic Island eller webbläsaren.
    func open(_ url: URL) {
        if let to = Links.door(url) {
            enter(to)
        } else if let chat = Links.chat(url) {
            early = chat
            pass()
        } else if let link = PairingLink(url.absoluteString) {
            pairing = Task {
                do {
                    let server = try await Server.pair(link)
                    if Keys.save(server) { tell("ihop") } else { tell("nekad", ["why": "Nyckeln gick inte att spara i telefonen. Öppna länken igen."]) }
                } catch { tell("nekad", ["why": (error as? Server.Refused)?.why ?? "Det gick inte. Öppna länken igen."]) }
            }
        }
    }
}

enum Touch {
    @MainActor static func feel(_ kind: String) {
        switch kind {
        case "klar": UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "val": UISelectionFeedbackGenerator().selectionChanged()
        default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

extension UIViewController {
    /// Den som ligger överst, så att nya blad hamnar ovanpå.
    var top: UIViewController { presentedViewController.map(\.top) ?? self }
}
