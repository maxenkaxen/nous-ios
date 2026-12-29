import ActivityKit
import UIKit
import UserNotifications

// Fungerar som i Duet: medan appen är stängd håller iOS en förfrågan öppen mot servern. När svaret är klart väcks appen
// en stund, visar en notis och tar bort arbetet från Dynamic Island. Hinner telefonen inte skickar servern en notis genom Bark.

/// Bakgrundstid som alltid lämnas tillbaka, även när iOS avbryter.
@MainActor
final class Errand {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
        id = UIApplication.shared.beginBackgroundTask(withName: "nous") { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Lokala notiser fungerar med ett gratis Apple-konto, till skillnad från push.
@MainActor
enum Notices {
    private static var asked = false

    /// Frågar om lov första gången något är på gång.
    static func prepare() {
        guard !asked else { return }
        asked = true
        Task {
            let center = UNUserNotificationCenter.current()
            guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
    }

    /// En notis per chatt. En ny ersätter den gamla. Falskt om den inte gick att visa.
    static func show(_ chat: String, title: String, body: String) async -> Bool {
        // Utan tillåtelse säger iOS inte ifrån, notisen bara försvinner.
        let allowed = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        guard allowed == .authorized || allowed == .provisional else { return false }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["link": "nous://chatt/" + chat]
        do { try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "nous-" + chat, content: content, trigger: nil)) } catch { return false }
        return true
    }

    static func clear() { UNUserNotificationCenter.current().removeAllDeliveredNotifications() }
}

/// Arbetet på låsskärmen och i Dynamic Island, ett för varje chatt där ett svar är på väg.
@MainActor
final class Island {
    static let shared = Island()

    private func live(_ chat: String) -> Activity<NousActivity>? {
        Activity<NousActivity>.activities.first { $0.attributes.chat == chat && ($0.activityState == .active || $0.activityState == .stale) }
    }

    /// Kallas varje gång läget ändras i en chatt.
    func follow(_ chat: String, in store: Store) {
        let active = UIApplication.shared.applicationState == .active
        guard let turn = store.turns[chat] else {
            // Är appen stängd tar väntaren hand om svaret, så att det blir en notis.
            if active { remove(chat) }
            return
        }
        let state = NousActivity.ContentState(doing: String(turn.doing.prefix(120)), helpers: turn.helpers.map(\.done))
        if active {
            Notices.prepare()
            if !Waiter.shared.waiting.contains(chat), let service = Keys.load() { Waiter.shared.wait(chat, on: service) }
        }
        if let live = live(chat) {
            guard live.content.state != state, live.content.state.answer == nil else { return }
            Task { await live.update(ActivityContent(state: state, staleDate: nil)) }
        } else if active, ActivityAuthorizationInfo().areActivitiesEnabled {
            let bot = store.bots.first { $0.id == chat }
            start(NousActivity(chat: chat, title: store.title(chat), animal: bot?.animal, since: turn.since), state)
        }
    }

    private func start(_ attributes: NousActivity, _ state: NousActivity.ContentState) {
        _ = try? Activity.request(attributes: attributes, content: ActivityContent(state: state, staleDate: nil))
    }

    private func remove(_ chat: String) {
        Waiter.shared.cancel(chat)
        if let live = live(chat) { Task { await live.end(nil, dismissalPolicy: .immediate) } }
    }

    /// Appen öppnades: det som är klart ska bort från låsskärmen.
    func arrived(_ store: Store) {
        Notices.clear()
        let known = Set(Activity<NousActivity>.activities.map(\.attributes.chat)).union(Waiter.shared.waiting)
        for chat in known where store.turns[chat] == nil { remove(chat) }
    }

    func clear() {
        Notices.clear()
        for chat in Set(Activity<NousActivity>.activities.map(\.attributes.chat)).union(Waiter.shared.waiting) { remove(chat) }
    }

    /// Svaret kom medan appen var stängd.
    fileprivate func answered(_ news: Waiter.News) async {
        guard UIApplication.shared.applicationState != .active else { return }
        let errand = Errand()
        defer { errand.end() }
        // Har Bark redan visat den, eller är den läst, räcker det. Svarar servern inte visas den hellre två gånger än ingen.
        var shown = false
        if let service = Keys.load() { shown = (try? await service.claim([news.id]))?.contains(news.id) ?? false }
        if !shown { shown = await Notices.show(news.chat, title: news.title, body: news.body) }
        guard let live = live(news.chat), live.content.state.answer == nil else { return }
        // Notisen tar över, så att svaret inte står två gånger på låsskärmen.
        if shown { return await live.end(nil, dismissalPolicy: .immediate) }
        var state = live.content.state
        (state.answer, state.needs) = (news.body, news.needs)
        let content = ActivityContent(state: state, staleDate: nil)
        await live.update(content, alertConfiguration: AlertConfiguration(title: "\(news.title)", body: "\(news.body)", sound: .default))
        await live.end(content, dismissalPolicy: .after(.now + 30 * 60))
    }

    fileprivate func lost(_ chat: String) async {
        guard UIApplication.shared.applicationState != .active, let live = live(chat), live.content.state.answer == nil else { return }
        var state = live.content.state
        state.doing = "Öppna appen för mer"
        await live.update(ActivityContent(state: state, staleDate: nil))
    }

    /// För bygget: provar ön med alltmer innehåll och skriver ner om iOS kunde rita den. Den sista står kvar för bilden.
    func demo() {
        Task {
            // Ett arbete får bara startas när appen är framme.
            while UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .milliseconds(200)) }
            var lines: [String] = []
            for (name, animal, helpers) in [("en vanlig chatt", nil, []), ("en bot", Animal.uggla, []), ("en bot med sex hjälpare", Animal.katt, [true, true, false, false, false, false])] as [(String, Animal?, [Bool])] {
                do {
                    let live = try Activity.request(attributes: NousActivity(chat: "vera", title: "Vera", animal: animal, since: .now), content: ActivityContent(state: .init(doing: "Läser om värmepumpar", helpers: helpers), staleDate: nil))
                    try? await Task.sleep(for: .seconds(5))
                    lines.append("ön, \(name): \(live.activityState)")
                    if helpers.isEmpty { await live.end(nil, dismissalPolicy: .immediate) }
                } catch { lines.append("ön, \(name): \(error)") }
            }
            try? Data(lines.joined(separator: "\n").utf8).write(to: URL(fileURLWithPath: NSHomeDirectory() + "/Documents/on.txt"))
        }
    }
}

/// Förfrågan som iOS håller öppen åt appen. Servern svarar först när chatten har något nytt.
@MainActor
final class Waiter: NSObject, URLSessionDownloadDelegate {
    static let shared = Waiter()
    static let id = "se.nous.svar"

    struct News: Decodable {
        let id: String
        let chat: String
        let title: String
        let body: String
        let needs: Bool
    }

    /// Systemet vill veta när appen har tagit hand om svaret.
    private var handled: (() -> Void)?
    private var pending: Task<Void, Never>?
    // iOS kan lämna svaret till en nystartad app.
    private var latest = UserDefaults.standard.dictionary(forKey: Waiter.id) as? [String: Int] ?? [:] {
        didSet { UserDefaults.standard.set(latest, forKey: Self.id) }
    }
    var waiting: Set<String> { Set(latest.keys) }

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.id)
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.timeoutIntervalForRequest = 26 * 60
        config.timeoutIntervalForResource = 2 * 3600
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    func wait(_ chat: String, on service: HTTPService) {
        let task = session.downloadTask(with: service.waiting(chat))
        task.taskDescription = chat
        latest[chat] = task.taskIdentifier
        task.resume()
    }

    func cancel(_ chat: String) {
        guard latest.removeValue(forKey: chat) != nil else { return }
        session.getAllTasks { tasks in
            Task { @MainActor in
                // En nyare fråga i samma chatt ska fortsätta vänta.
                for task in tasks where task.taskDescription == chat && self.latest[chat] != task.taskIdentifier { task.cancel() }
            }
        }
    }

    func reconnect(_ handled: @escaping () -> Void) {
        self.handled = handled
        _ = session
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        MainActor.assumeIsolated {
            var news: News?
            if (downloadTask.response as? HTTPURLResponse)?.statusCode == 200, let data = try? Data(contentsOf: location) { news = try? JSONDecoder().decode(News.self, from: data) }
            finish(downloadTask, news)
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard error != nil else { return }
        MainActor.assumeIsolated { finish(task, nil) }
    }

    private func finish(_ task: URLSessionTask, _ news: News?) {
        guard let chat = task.taskDescription else { return }
        let before = pending
        pending = Task {
            await before?.value
            guard latest[chat] == task.taskIdentifier else { return }
            latest[chat] = nil
            if let news, news.chat == chat { await Island.shared.answered(news) } else { await Island.shared.lost(chat) }
        }
    }

    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        MainActor.assumeIsolated {
            let complete = handled, work = pending
            (handled, pending) = (nil, nil)
            Task { @MainActor in
                await work?.value
                complete?()
            }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Trycket på en notis kan komma innan appens modell finns.
    static var open: ((URL) -> Void)? { didSet { if let url = early { early = nil; open?(url) } } }
    private static var early: URL?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        guard identifier == Waiter.id else { return completionHandler() }
        Waiter.shared.reconnect(completionHandler)
    }

    /// På väg ut ur appen räknas den fortfarande som framme. Då ska notisen ändå synas och vibrera.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                           withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void) {
        Task { @MainActor in completionHandler(UIApplication.shared.applicationState == .active ? [] : [.banner, .list, .sound]) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                           withCompletionHandler completionHandler: @escaping @Sendable () -> Void) {
        let raw = response.notification.request.content.userInfo["link"] as? String
        Task { @MainActor in
            if let url = raw.flatMap(URL.init(string:)) { if let open = Self.open { open(url) } else { Self.early = url } }
            completionHandler()
        }
    }
}
