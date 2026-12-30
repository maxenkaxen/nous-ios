import ActivityKit
import UIKit
import UserNotifications

// Fungerar som i Duet: medan appen är stängd håller iOS en förfrågan öppen mot servern. När svaret är klart väcks appen
// en stund, visar en notis och tar bort arbetet från Dynamic Island. Hinner telefonen inte skickar servern en notis genom Bark.

/// Bakgrundstid som alltid lämnas tillbaka, även när iOS avbryter.
@MainActor
final class Errand {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() { id = UIApplication.shared.beginBackgroundTask(withName: "hugin") { [weak self] in MainActor.assumeIsolated { self?.end() } } }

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
        guard !asked, Demo.scene == nil else { return }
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

    private func live(_ chat: String) -> Activity<HuginActivity>? { Activity<HuginActivity>.activities.first { $0.attributes.chat == chat && ($0.activityState == .active || $0.activityState == .stale) } }

    /// Kallas när ett svar börjar och varje gång det händer något nytt i det.
    func follow(_ chat: String, title: String, figure: String, color: String, doing: String) {
        guard Links.isID(chat) else { return }
        let active = UIApplication.shared.applicationState == .active, state = HuginActivity.ContentState(doing: String(doing.prefix(120)))
        if active, Demo.scene == nil {
            Notices.prepare()
            if !Waiter.shared.waiting.contains(chat), let server = Keys.load() { Waiter.shared.wait(chat, on: server) }
        }
        // En stafett byter bot mitt i. Då behövs ett nytt arbete, för fågeln hör till det gamla.
        if let live = live(chat), live.attributes.figure == figure || !active {
            guard live.content.state != state, live.content.state.answer == nil else { return }
            Task { await live.update(ActivityContent(state: state, staleDate: nil)) }
        } else if active, ActivityAuthorizationInfo().areActivitiesEnabled {
            if let live = live(chat) { Task { await live.end(nil, dismissalPolicy: .immediate) } }
            _ = try? Activity.request(attributes: HuginActivity(chat: chat, title: title, figure: figure, color: color, since: .now), content: ActivityContent(state: state, staleDate: nil))
        }
    }

    /// Svaret kom medan appen var framme.
    func remove(_ chat: String) {
        // Är appen stängd tar väntaren hand om svaret, så att det blir en notis.
        guard UIApplication.shared.applicationState == .active else { return }
        Waiter.shared.cancel(chat)
        for old in Activity<HuginActivity>.activities where old.attributes.chat == chat { Task { await old.end(nil, dismissalPolicy: .immediate) } }
    }

    /// Bara de här chatterna har ett svar på väg, säger servern.
    func keep(only chats: Set<String>) {
        guard UIApplication.shared.applicationState == .active else { return }
        for chat in Set(Activity<HuginActivity>.activities.map(\.attributes.chat)).union(Waiter.shared.waiting).subtracting(chats) { remove(chat) }
    }

    /// Svaret kom medan appen var stängd.
    fileprivate func answered(_ news: Waiter.News) async {
        guard UIApplication.shared.applicationState != .active else { return }
        let errand = Errand()
        defer { errand.end() }
        // Har Bark redan visat den, eller är den läst, räcker det. Svarar servern inte visas den hellre två gånger än ingen.
        var shown = await Keys.load()?.claim([news.id])?.contains(news.id) ?? false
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
        await live.update(ActivityContent(state: .init(doing: "Öppna appen för mer"), staleDate: nil))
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

    func wait(_ chat: String, on server: Server) {
        guard let request = server.waiting(chat) else { return }
        let task = session.downloadTask(with: request)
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
