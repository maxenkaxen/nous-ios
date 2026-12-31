import UIKit
import WebKit

/// Hela appen är en enda webbvy med sidorna i `web/`. Den här håller ordning på tangentbordet, kanterna och omstarter.
final class Screen: UIViewController, UIScrollViewDelegate, WKNavigationDelegate, WKUIDelegate {
    static let home = URL(string: "app://hugin/index.html")!

    let web: WKWebView
    /// Syns aldrig. På den läses tangentbordets kurva av.
    private let guide = UIView()
    /// Vart tangentbordet ska, tills det har börjat röra sig.
    private var goal: [String: Any] = [:]
    private var start: CADisplayLink?
    private var waited = 0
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
        view.addSubview(guide)
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor), web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor), web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        Keyboard.tame(web)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardMoves), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        load()
    }

    /// Webbvyn är alltid lika hög. Sidan får veta vart tangentbordet ska, hur länge och i vilken kurva, och flyttar fältet likadant.
    @objc private func keyboardMoves(_ note: Notification) {
        guard let info = note.userInfo, let keys = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let place = keys.isEmpty ? keys : (view as UICoordinateSpace).convert(keys, from: (note.object as? UIScreen ?? view.window?.screen)?.coordinateSpace ?? view)
        let high = keys.isEmpty ? 0 : min(max(0, view.bounds.maxY - place.minY), view.bounds.height * 0.7)
        let seconds = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0, curve = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int ?? 7
        let motion = Motion.read(guide, seconds: seconds, curve: curve)
        start?.invalidate()
        start = nil
        goal = ["h": Double(high), "ms": motion.seconds * 1000, "kurva": motion.steps]
        guard seconds > 0, UIApplication.shared.applicationState == .active else { return begin(0) }
        // iOS säger till innan tangentbordet är laddat, och första gången kan det dröja. Den osynliga vyn åker i samma omgång,
        // så när den har börjat har tangentbordet också det. Först då får sidan veta, annars hinner fältet före.
        guide.center.x = 0
        UIView.animate(withDuration: seconds, delay: 0, options: UIView.AnimationOptions(rawValue: UInt(max(0, curve)) << 16)) { self.guide.center.x = 100 }
        guard guide.layer.animationKeys()?.isEmpty == false else { return begin(0) }
        waited = 0
        let link = CADisplayLink(target: self, selector: #selector(keyboardStarts))
        link.add(to: .main, forMode: .common)
        start = link
    }

    @objc private func keyboardStarts() {
        waited += 1
        let moves = guide.layer.animationKeys()?.compactMap { guide.layer.animation(forKey: $0) }.first { $0.beginTime > 0 }
        guard moves != nil || waited > 12 else { return }
        begin(moves.map { max(0, guide.layer.convertTime(CACurrentMediaTime(), from: nil) - $0.beginTime) } ?? 0)
    }

    /// Så många sekunder har tangentbordet redan rört sig.
    private func begin(_ gone: Double) {
        start?.invalidate()
        start = nil
        goal["sedan"] = (Date().timeIntervalSince1970 - gone) * 1000
        Bridge.shared.tell("tangentbord", goal)
    }

    func load() {
        guard isViewLoaded else { return }
        Bridge.shared.restarts()
        var url = Self.home
        if let scene { url.append(queryItems: [URLQueryItem(name: "demo", value: scene)]) }
        web.load(URLRequest(url: url))
    }

    /// Sidorna rullar inuti sig själva. Webbvyn får aldrig flytta på hela skärmen när tangentbordet kommer upp.
    func scrollViewDidScroll(_ scrollView: UIScrollView) { if scrollView.contentOffset != .zero { scrollView.contentOffset = .zero } }

    /// iOS stänger webbvyn när minnet tar slut i bakgrunden. Då börjar den om på samma ställe, och det sparade visas direkt.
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

/// Hur tangentbordet rör sig. iOS har en egen fjäder för det och säger bara dess nummer. Därför får UIKit flytta en osynlig vy likadant, och så räknas kurvan ut ur den rörelsen.
struct Motion {
    var seconds = 0.0
    /// Hur långt på väg det är, från 0 till 1, med lika lång tid mellan stegen. Tomt om iOS inte säger något.
    var steps: [Double] = []

    @MainActor static func read(_ view: UIView, seconds: Double, curve: Int) -> Motion {
        guard seconds > 0 else { return Motion() }
        view.layer.removeAllAnimations()
        view.center.x = 0
        UIView.animate(withDuration: seconds, delay: 0, options: UIView.AnimationOptions(rawValue: UInt(max(0, curve)) << 16)) { view.center.x = 100 }
        defer { view.layer.removeAllAnimations() }
        guard let move = view.layer.animationKeys()?.compactMap({ view.layer.animation(forKey: $0) }).first else { return Motion(seconds: seconds) }
        return of(move, or: seconds)
    }

    static func of(_ move: CAAnimation, or seconds: Double) -> Motion {
        let long = move.duration > 0 ? move.duration : seconds
        guard let place = curve(move, long) else { return Motion(seconds: long) }
        let steps = (0...60).map { n in (place(Double(n) / 60) * 10_000).rounded() / 10_000 }
        return steps.allSatisfy(\.isFinite) ? Motion(seconds: long, steps: steps) : Motion(seconds: long)
    }

    private static func curve(_ move: CAAnimation, _ long: Double) -> ((Double) -> Double)? {
        if let spring = move as? CASpringAnimation {
            let speed = sqrt(spring.stiffness / spring.mass), damp = spring.damping / (2 * sqrt(spring.stiffness * spring.mass)), first = spring.initialVelocity
            // Core Animation räknar en hårt dämpad fjäder som precis dämpad.
            guard damp < 1 else { return { x in let t = x * long; return 1 - (1 + (speed - first) * t) * exp(-speed * t) } }
            let swing = speed * sqrt(1 - damp * damp), side = (damp * speed - first) / swing
            return { x in let t = x * long; return 1 - exp(-damp * speed * t) * (cos(swing * t) + side * sin(swing * t)) }
        }
        guard let timing = move.timingFunction else { return nil }
        var a = [Float](repeating: 0, count: 2), b = a
        timing.getControlPoint(at: 1, values: &a)
        timing.getControlPoint(at: 2, values: &b)
        func at(_ p: Float, _ q: Float, _ t: Double) -> Double { 3 * Double(p) * t * (1 - t) * (1 - t) + 3 * Double(q) * t * t * (1 - t) + t * t * t }
        let (x1, y1, x2, y2) = (a[0], a[1], b[0], b[1])
        return { x in
            var low = 0.0, high = 1.0
            for _ in 0..<30 { let t = (low + high) / 2; if at(x1, x2, t) < x { low = t } else { high = t } }
            return at(y1, y2, low)
        }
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
