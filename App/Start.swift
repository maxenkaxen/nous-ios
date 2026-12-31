import UIKit
import UserNotifications

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Door.enter = { Bridge.shared.enter($0) }
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = SceneDelegate.self
        return config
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
            if let url = raw.flatMap(URL.init(string:)) { Bridge.shared.open(url) }
            completionHandler()
        }
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        // Länken kan vara det som startade appen, så den måste vara känd innan sidan frågar.
        for context in options.urlContexts { Bridge.shared.open(context.url) }
        if let item = options.shortcutItem { choose(item) }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        window.backgroundColor = .black
        window.rootViewController = Screen(scene: Demo.scene)
        window.makeKeyAndVisible()
        self.window = window
        Demo.run()
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) { for context in contexts { Bridge.shared.open(context.url) } }
    /// Menyn när man håller inne ikonen. Raderna står i `project.yml`.
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) { completionHandler(choose(shortcutItem)) }
    @discardableResult private func choose(_ item: UIApplicationShortcutItem) -> Bool {
        guard let door = Door(rawValue: item.type) else { return false }
        Bridge.shared.enter(door)
        return true
    }
    func sceneDidBecomeActive(_ scene: UIScene) { Bridge.shared.visible(true) }
    func sceneDidEnterBackground(_ scene: UIScene) { Bridge.shared.visible(false) }
}
