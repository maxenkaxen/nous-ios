import UIKit
import WebKit

/// Hela appen är en enda webbvy med sidorna i `web/`. Den här håller ordning på tangentbordet, kanterna och omstarter.
final class Screen: UIViewController, UIScrollViewDelegate, WKNavigationDelegate, WKUIDelegate {
    static let home = URL(string: "app://hugin/index.html")!

    let web: WKWebView
    /// Skärmen med påhittat innehåll, när bygget tar bilder.
    var scene: String? { didSet { load() } }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    init(scene: String?) {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(Pages(), forURLScheme: "app")
        config.userContentController.addScriptMessageHandler(Bridge.shared, contentWorld: .page, name: "hugin")
        // Allt som ska sparas går genom bryggan.
        config.websiteDataStore = .nonPersistent()
        config.dataDetectorTypes = []
        Rate.free(config.preferences)
        web = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: config)
        self.scene = scene
        super.init(nibName: nil, bundle: nil)
        Bridge.shared.screen = self
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        web.isOpaque = false
        web.backgroundColor = .black
        web.underPageBackgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsLinkPreview = false
        web.scrollView.delegate = self
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        view.keyboardLayoutGuide.usesBottomSafeArea = false
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor), web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor), web.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
        Keyboard.tame(web)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardUp), name: UIResponder.keyboardWillShowNotification, object: nil)
        center.addObserver(self, selector: #selector(keyboardDown), name: UIResponder.keyboardWillHideNotification, object: nil)
        load()
    }

    @objc private func keyboardUp() { Bridge.shared.tell("tangentbord", ["upp": true]) }
    @objc private func keyboardDown() { Bridge.shared.tell("tangentbord", ["upp": false]) }

    func load() {
        guard isViewLoaded else { return }
        var url = Self.home
        if let scene { url.append(queryItems: [URLQueryItem(name: "demo", value: scene)]) }
        web.load(URLRequest(url: url))
    }

    /// Sidorna rullar inuti sig själva. Webbvyn får aldrig flytta på hela skärmen när tangentbordet kommer upp.
    func scrollViewDidScroll(_ scrollView: UIScrollView) { if scrollView.contentOffset != .zero { scrollView.contentOffset = .zero } }

    /// iOS stänger webbvyn när minnet tar slut i bakgrunden. Då börjar den om, och det sparade visas direkt.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        // Bara de egna sidorna får visas här. Länkar öppnas genom bryggan.
        guard let url = action.request.url else { return .cancel }
        return url.scheme == "app" && url.host() == "hugin" ? .allow : .cancel
    }
}

/// En webbvy håller sig nära 60 bilder i sekunden, även på skärmar som klarar 120. Här får sidorna följa skärmen i stället.
/// Inställningen har inget öppet namn. Finns den inte i en ny version av iOS händer ingenting, och då säger provet till.
@MainActor enum Rate {
    private static let feature: NSObject? = {
        let list = NSSelectorFromString("_features")
        guard WKPreferences.responds(to: list), let all = WKPreferences.perform(list)?.takeUnretainedValue() as? [NSObject] else { return nil }
        return all.first { $0.value(forKey: "key") as? String == "PreferPageRenderingUpdatesNear60FPSEnabled" }
    }()

    static func free(_ preferences: WKPreferences) {
        let name = NSSelectorFromString("_setEnabled:forFeature:")
        guard let feature, let method = class_getInstanceMethod(WKPreferences.self, name) else { return }
        typealias Change = @convention(c) (AnyObject, Selector, Bool, AnyObject) -> Void
        unsafeBitCast(method_getImplementation(method), to: Change.self)(preferences, name, false, feature)
    }

    /// Nil om inställningen inte finns.
    static func held(_ preferences: WKPreferences) -> Bool? {
        let name = NSSelectorFromString("_isEnabledForFeature:")
        guard let feature, let method = class_getInstanceMethod(WKPreferences.self, name) else { return nil }
        typealias Look = @convention(c) (AnyObject, Selector, AnyObject) -> Bool
        return unsafeBitCast(method_getImplementation(method), to: Look.self)(preferences, name, feature)
    }
}

/// Webbvyns egna vanor kring tangentbordet stängs av: den flyttar sidan, och den lägger en rad med pilar ovanför tangenterna.
enum Keyboard {
    @MainActor static func tame(_ web: WKWebView) {
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification, UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification] {
            NotificationCenter.default.removeObserver(web, name: name, object: nil)
        }
        guard let content = web.scrollView.subviews.first(where: { NSStringFromClass(type(of: $0)).hasPrefix("WKContent") }), let original = object_getClass(content) else { return }
        let name = "HuginContentView"
        if let made = NSClassFromString(name) { object_setClass(content, made); return }
        guard let made = objc_allocateClassPair(original, name, 0) else { return }
        let none: @convention(block) (AnyObject) -> UIView? = { _ in nil }
        class_addMethod(made, #selector(getter: UIResponder.inputAccessoryView), imp_implementationWithBlock(none), "@@:")
        // Sidan får sätta markören i ett fält även en stund efter trycket, som när man väljer Ändra i ett kort.
        let focus = NSSelectorFromString("_elementDidFocus:userIsInteracting:blurPreviousNode:activityStateChanges:userObject:")
        if let method = class_getInstanceMethod(original, focus) {
            typealias Focus = @convention(c) (AnyObject, Selector, UnsafeRawPointer, Bool, Bool, UInt32, AnyObject?) -> Void
            let before = unsafeBitCast(method_getImplementation(method), to: Focus.self)
            let block: @convention(block) (AnyObject, UnsafeRawPointer, Bool, Bool, UInt32, AnyObject?) -> Void = { before($0, focus, $1, true, $3, $4, $5) }
            class_addMethod(made, focus, imp_implementationWithBlock(block), method_getTypeEncoding(method))
        }
        objc_registerClassPair(made)
        object_setClass(content, made)
    }
}
