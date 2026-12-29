import Foundation
import XCTest
@testable import Nous

/// En tjänst som gör det provet säger. Varje fråga får nästa manus i kön.
private actor Script: Service {
    enum Step { case say(Int, TurnEvent), wait(Double), drop, refuse(ServiceError) }
    private var scripts: [[Step]]
    private(set) var asks: [Ask] = []
    private(set) var stopped: [String] = []
    var list = Overview(chats: [], brains: [], brain: nil)
    var fault: ServiceError?

    init(_ scripts: [[Step]] = []) { self.scripts = scripts }
    func set(_ list: Overview, fault: ServiceError? = nil) { self.list = list; self.fault = fault }

    func overview() throws -> Overview { if let fault { throw fault }; return list }
    func messages(_ chat: String) throws -> [Message] { if let fault { throw fault }; return [Message(id: "m", role: .du, text: "gammal", at: .now)] }
    func stop(_ ask: String) { stopped.append(ask) }
    func delete(_ chat: String) throws { if let fault { throw fault } }
    func rename(_ chat: String, _ title: String) throws { if let fault { throw fault } }
    func choose(_ brain: String) throws { if let fault { throw fault } }
    func photo(_ id: String) throws -> Data { if let fault { throw fault }; return Data(id.utf8) }
    func search(_ text: String) throws -> [Hit] { [Hit(id: "b", snippet: "…" + text)] }
    private func next(_ ask: Ask) -> [Step] { asks.append(ask); return scripts.isEmpty ? [.drop] : scripts.removeFirst() }

    nonisolated func ask(_ ask: Ask) -> AsyncThrowingStream<Numbered, Error> {
        AsyncThrowingStream { out in
            let work = Task {
                for step in await next(ask) {
                    switch step {
                    case .say(let n, let event): out.yield(Numbered(number: n, event: event))
                    case .wait(let s): try? await Task.sleep(for: .seconds(s))
                    case .drop: return out.finish(throwing: ServiceError.lost)
                    case .refuse(let error): return out.finish(throwing: error)
                    }
                }
                out.finish()
            }
            out.onTermination = { _ in work.cancel() }
        }
    }
}

@MainActor
final class StoreTests: XCTestCase {
    private func answer(_ text: String) -> Message { Message(id: "s", role: .nous, text: text, at: .now, brain: "moln") }

    private func until(_ what: String, _ test: () async -> Bool) async {
        for _ in 0..<400 { if await test() { return }; try? await Task.sleep(for: .milliseconds(5)) }
        XCTFail("kom aldrig till: " + what)
    }

    private func store(_ service: Service, pace: Double = 0.01) -> Store {
        var n = 0
        return Store(service: service, pace: pace) { n += 1; return "id\(n)" }
    }

    func testQuestionGetsAnAnswer() async {
        let service = Script([[.say(1, .title("Ackord")), .say(2, .thinking), .wait(0.05), .say(3, .searching("gitarr")), .wait(0.05), .say(4, .text("He")), .say(5, .text("j")), .wait(0.03), .say(6, .done(answer("Hej")))]])
        let store = store(service)
        XCTAssertFalse(store.canSend)
        store.draft = "  Fråga nummer 17 \n"
        store.send()
        XCTAssertEqual(store.draft, "")
        XCTAssertEqual(store.turn?.stage, .touching)
        XCTAssertEqual(store.chat?.title, "Fråga nummer 17")
        await until("söker") { store.turn?.stage == .searching("gitarr") }
        await until("svarar") { store.turn?.stage == .answering && store.turn?.text == "Hej" }
        await until("klar") { store.turn == nil }
        XCTAssertEqual(store.shown.map(\.text), ["Fråga nummer 17", "Hej"])
        XCTAssertEqual(store.chat?.title, "Ackord")
        let asks = await service.asks
        XCTAssertEqual(asks, [Ask(id: "id2", chat: "id1", text: "Fråga nummer 17", mode: .chat)])
    }

    func testFastAnswerIsNotHeldBackByTheFingers() async {
        let store = store(Script([[.say(1, .text("Snabbt")), .wait(5)]]), pace: 1)
        store.draft = "Hej"
        store.send()
        await until("texten syns") { store.turn?.stage == .answering && store.turn?.text == "Snabbt" }
        store.connect(nil)
    }

    func testFingersMeetBeforeTheThinker() async {
        let store = store(Script([[.say(1, .searching("x")), .wait(2)]]), pace: 0.2)
        var touched = 0
        store.onTouch = { touched += 1 }
        store.draft = "Hej"
        store.send()
        await until("servern svarade") { store.turn?.next == .searching("x") }
        XCTAssertEqual(store.turn?.stage, .touching)
        await until("söker") { store.turn?.stage == .searching("x") }
        XCTAssertEqual(touched, 1)
        store.connect(nil)
    }

    func testBrokenLineContinuesTheSameAnswer() async {
        let service = Script([[.say(1, .thinking), .say(2, .text("Ett ")), .drop], [.drop], [.say(2, .text("Ett ")), .say(3, .text("två")), .say(4, .done(answer("Ett två")))]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        await until("klar") { store.turn == nil }
        XCTAssertEqual(store.shown.last?.text, "Ett två")
        let asks = await service.asks
        XCTAssertEqual(asks.map(\.after), [0, 2, 2])
        XCTAssertEqual(Set(asks.map(\.id)).count, 1)
    }

    func testLostQuestionCanBeSentAgain() async {
        let service = Script(Array(repeating: [.drop], count: 6) + [[.say(1, .done(answer("Till slut")))]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        await until("försöker igen") { store.link == .retrying }
        await until("gav upp") { store.turn == nil && store.lost[store.current] != nil }
        XCTAssertEqual(store.shown.map(\.text), ["Hej"])
        store.redo()
        await until("klar") { store.shown.last?.text == "Till slut" }
        XCTAssertNil(store.lost[store.current])
        XCTAssertEqual(store.link, .ok)
        let asks = await service.asks
        XCTAssertEqual(Set(asks.map(\.id)).count, 1)
        XCTAssertNil(asks.last?.redo)
    }

    func testRefusalIsShownAndNotRepeated() async {
        let service = Script([[.refuse(.refused("Frågan är för lång."))]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        await until("klar") { store.turn == nil }
        XCTAssertEqual(store.shown.last?.fault, "Frågan är för lång.")
        let count = await service.asks.count
        XCTAssertEqual(count, 1)
    }

    func testStopKeepsWhatWasWritten() async {
        let service = Script([[.say(1, .text("Halva")), .wait(5)]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        await until("text") { store.turn?.text == "Halva" }
        store.stop()
        await until("stoppad") { store.turn == nil }
        XCTAssertEqual(store.shown.last?.text, "Halva")
        XCTAssertEqual(store.shown.last?.stopped, true)
        let stopped = await service.stopped
        XCTAssertEqual(stopped, ["id2"])
    }

    func testRedoReplacesTheAnswer() async {
        let service = Script([[.say(1, .done(answer("Ett")))], [.say(1, .done(answer("Två")))]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        await until("första") { store.shown.count == 2 }
        store.redo()
        XCTAssertEqual(store.shown.count, 1)
        XCTAssertEqual(store.turn?.stage, .thinking)
        await until("andra") { store.shown.last?.text == "Två" }
        XCTAssertEqual(store.shown.count, 2)
        let last = await service.asks.last
        XCTAssertEqual(last?.redo, "id2")
    }

    func testAnswerContinuesInTheBackground() async {
        let service = Script([[.say(1, .thinking), .wait(0.08), .say(2, .done(answer("Bakom")))]])
        let store = store(service)
        store.draft = "Hej"
        store.send()
        let first = store.current
        store.startNew(.kod)
        XCTAssertNotEqual(store.current, first)
        XCTAssertTrue(store.isEmpty)
        XCTAssertEqual(store.mode, .kod)
        await until("klar") { store.messages[first]?.last?.text == "Bakom" }
        // En tom chatt återanvänds.
        let empty = store.current
        store.startNew()
        XCTAssertEqual(store.current, empty)
    }

    func testSearchFindsTitlesAndContents() async {
        let store = store(Script())
        let chat = { Chat(id: $0, title: $1, mode: .chat, updated: .now) }
        store.restore(Overview(chats: [chat("a", "Lätta gitarrackord"), chat("b", "Middag"), chat("c", "Resan")], brains: [], brain: nil), ["c": [answer("Ta med gitarren")]])
        XCTAssertEqual(store.found("GITARR").map(\.id), ["a", "c"])
        await store.search("gitarr")
        XCTAssertEqual(store.found("gitarr").map(\.id), ["a", "b", "c"])
        await store.search("")
        XCTAssertEqual(store.hits, [])
    }

    func testFilesFollowTheQuestionOnce() async {
        let service = Script([[.say(1, .done(answer("Ett")))]]), store = store(service)
        store.attach(Attachment(name: "stor.txt", text: String(repeating: "a", count: Attachment.limit + 1)))
        XCTAssertTrue(store.files.isEmpty)
        XCTAssertNotNil(store.notice)
        store.attach(Attachment(name: "a.txt", text: "ett"))
        store.attach(Attachment(name: "a.txt", text: "två"))
        store.draft = "Läs"
        store.send()
        XCTAssertEqual(store.shown.first?.files, ["a.txt"])
        XCTAssertTrue(store.files.isEmpty)
        await until("klar") { store.turn == nil }
        let asks = await service.asks
        XCTAssertEqual(asks.first?.files, [Attachment(name: "a.txt", text: "två")])
    }

    func testPhotosFollowTheQuestionAndCanBeSentAgain() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nous-prov-" + UUID().uuidString), shelf = Shelf(folder: folder)
        defer { shelf.clear() }
        // Servern säger nej, sedan bryts linan efter att frågan kommit fram.
        let service = Script([[.refuse(.refused("Vänta."))], [.say(1, .thinking), .drop], [.say(2, .done(answer("En kaktus")))]])
        var n = 0
        let store = Store(service: service, shelf: shelf, pace: 0.01) { n += 1; return "id\(n)" }
        let picture = Data([1, 2, 3])
        for _ in 0..<5 { store.attach(picture) }
        XCTAssertEqual(store.photos.count, Photo.most)
        XCTAssertNotNil(store.notice)
        store.photos.dropFirst().forEach(store.remove)
        XCTAssertTrue(store.canSend)
        store.send()
        XCTAssertTrue(store.photos.isEmpty)
        XCTAssertEqual(store.chat?.title, "Bild")
        let id = try XCTUnwrap(store.shown.first?.photos?.first)
        await until("nekad") { store.turn == nil }
        store.redo()
        await until("klar") { store.shown.last?.text == "En kaktus" }
        let asks = await service.asks
        XCTAssertEqual(asks.map { $0.photos?.map(\.id) }, [[id], [id], nil])
        // Först från telefonen, annars från servern.
        let near = await store.photo(id), far = await store.photo("annan")
        XCTAssertEqual(near, picture)
        XCTAssertEqual(far, Data("annan".utf8))
        XCTAssertEqual(shelf.load("annan"), far)
        XCTAssertNil(shelf.load("../annan"))
    }

    func testSectionsKeepTheirOwnChats() {
        let store = store(Script()), chat = { (id: String, mode: Mode) in Chat(id: id, title: id, mode: mode, updated: .now) }
        store.restore(Overview(chats: [chat("a", .chat), chat("b", .kod), chat("c", .chat)], brains: [], brain: nil), [:])
        XCTAssertEqual(store.chats(in: .chat).map(\.id), ["a", "c"])
        XCTAssertEqual(store.chats(in: .kod).map(\.id), ["b"])
    }

    /// Hela vägen: spara på telefonen, starta om utan nät och läs den gamla chatten.
    func testChatsSurviveARestartWithoutNetwork() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nous-prov-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = Archive(folder: folder)
        XCTAssertNil(archive.load())
        let service = Script([[.say(1, .done(answer("Tandborste")))]])
        let store = store(service)
        store.onChange = { archive.save(store.overview, store.messages) }
        store.draft = "Packlista"
        store.send()
        await until("klar") { store.turn == nil }
        let id = store.current

        let saved = try XCTUnwrap(archive.load())
        let dead = Script()
        await dead.set(saved.overview, fault: .lost)
        let next = self.store(dead)
        next.restore(saved.overview, saved.messages)
        await next.refresh()
        XCTAssertEqual(next.link, .lost)
        await next.open(id)
        XCTAssertEqual(next.shown.map(\.text), ["Packlista", "Tandborste"])
        archive.clear()
        XCTAssertNil(archive.load())
    }

    func testOldChatsAreReadableWithoutNetwork() async {
        let service = Script(), store = store(service)
        let chat = Chat(id: "gammal", title: "Packlista", mode: .chat, updated: .now)
        store.restore(Overview(chats: [chat], brains: [], brain: nil), ["gammal": [answer("Tandborste")]])
        await service.set(store.overview, fault: .lost)
        await store.refresh()
        XCTAssertTrue(store.offline)
        XCTAssertEqual(store.chats, [chat])
        await store.open("gammal")
        XCTAssertEqual(store.shown.map(\.text), ["Tandborste"])
        await store.delete("gammal")
        XCTAssertEqual(store.chats, [chat])
        XCTAssertNotNil(store.notice)
        await service.set(store.overview)
        await store.refresh()
        XCTAssertFalse(store.offline)
        await store.rename("gammal", " Resan ")
        XCTAssertEqual(store.chat?.title, "Resan")
        await store.delete("gammal")
        XCTAssertEqual(store.chats, [])
        XCTAssertNotEqual(store.current, "gammal")
        await service.set(store.overview, fault: .unpaired)
        await store.refresh()
        XCTAssertTrue(store.unpaired)
    }
}
