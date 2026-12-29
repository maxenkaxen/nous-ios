import Observation
import SwiftUI

/// Sidorna ligger bredvid varandra: chatten, listan med bottar och chatten med en av dem. Sidan bredvid följer med fingret.
@MainActor @Observable
final class Pager {
    /// Hur långt sidorna är dragna. Negativt är mot nästa sida.
    private(set) var pull = 0.0
    /// Sidan som syns bredvid medan man sveper.
    private(set) var beside: Spot?
    /// Sant när sidan bredvid täcker mest av skärmen.
    private var leaning = false
    /// Listan med bottar ritas streck för streck när man kommer från chatten, men inte när man backar från en bot.
    private(set) var draws = true
    var width = 390.0
    /// Sidorna glider på plats. Då väntar nya svep.
    @ObservationIgnored private var busy = false
    @ObservationIgnored private let store: Store

    init(store: Store) { self.store = store }

    /// Var sidan ligger i sidled. Noll är mitt på skärmen.
    func place(_ spot: Spot) -> Double { Double(spot.rawValue - store.spot.rawValue) * width + pull }
    var shown: [Spot] { Spot.allCases.filter { $0 == store.spot || $0 == beside } }
    /// Sidan som rubriken gäller.
    var heading: Spot { leaning ? beside ?? store.spot : store.spot }

    /// Sidan åt det hållet, om det finns en.
    private func next(_ way: Double) -> Spot? {
        switch store.spot {
        case .chat: way < 0 ? .bots : nil
        case .bots: way > 0 ? .chat : nil
        case .bot: way > 0 ? .bots : nil
        }
    }

    func can(_ way: Double) -> Bool { !busy && next(way) != nil }

    func drag(_ x: Double) {
        guard !busy, let next = beside ?? next(x) else { return }
        show(next)
        move(next.rawValue > store.spot.rawValue ? Ease.clamp(x, -width, 0) : Ease.clamp(x, 0, width))
    }

    /// Fingret släppte. `speed` är punkter i sekunden.
    func drop(_ x: Double, speed: Double, calm: Bool) {
        guard !busy, let next = beside else { return }
        let way = next.rawValue > store.spot.rawValue ? -1.0 : 1.0
        busy = true
        // En tredjedel av skärmen räcker, eller ett kort och snabbt svep.
        if (x + speed * 0.2) * way > width * 0.33 { return arrive(next, calm: calm) }
        withAnimation(calm ? nil : .smooth(duration: 0.25)) { move(0) } completion: { self.rest() }
    }

    /// Till en sida bredvid, från en knapp.
    func go(_ spot: Spot, calm: Bool) {
        guard !busy, spot != store.spot else { return }
        guard !calm, abs(spot.rawValue - store.spot.rawValue) == 1 else { draws = true; return store.go(spot) }
        busy = true
        show(spot)
        Task {
            // Sidan måste finnas bredvid innan den kan glida in.
            try? await Task.sleep(for: .milliseconds(30))
            arrive(spot, calm: calm)
        }
    }

    /// Öppnar en bot ur listan. Chatten glider in från höger.
    func enter(_ id: String, calm: Bool) {
        let from = store.spot
        guard !busy, store.enter(id) else { return }
        Task { await store.load(id) }
        guard from == .bots, store.spot == .bot, !calm else { return }
        busy = true
        show(.bots)
        move(width)
        Task {
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.smooth(duration: 0.32)) { move(0) } completion: { self.rest() }
        }
    }

    private func show(_ spot: Spot) {
        guard beside != spot else { return }
        if spot == .bots { draws = store.spot == .chat }
        beside = spot
    }

    private func move(_ x: Double) {
        pull = x
        if (abs(x) > width / 2) != leaning { leaning.toggle() }
    }

    private func arrive(_ spot: Spot, calm: Bool) {
        let from = store.spot
        withAnimation(calm ? nil : .smooth(duration: 0.3)) { move(spot.rawValue > from.rawValue ? -width : width) } completion: {
            // En notis kan ha öppnat något annat under tiden.
            if self.store.spot == from { self.store.go(spot) }
            self.rest()
        }
    }

    private func rest() {
        move(0)
        beside = nil
        busy = false
    }
}

/// Flyttar det som ritas i sidled men inte platsen i layouten, så att teckningen bakom kan följa med på samma sätt.
struct Slide: GeometryEffect {
    var x: Double

    var animatableData: Double {
        get { x }
        set { x = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: x, y: 0)) }
}

/// En sida på sin plats i raden.
struct Sliding<Content: View>: View {
    @Environment(AppModel.self) private var model
    let spot: Spot
    @ViewBuilder let content: Content

    var body: some View { content.modifier(Slide(x: model.pager.place(spot)).ignoredByLayout()) }
}

/// Ett svep i sidled. Lämnar allt som rör sig uppåt eller nedåt i fred, och allt som börjar i något som själv går att rulla åt sidan.
struct Swipe: UIGestureRecognizerRepresentable {
    /// Var fingret började, och åt vilket håll det går.
    let allowed: (CGPoint, Double) -> Bool
    let moved: (Double) -> Void
    let ended: (Double, Double) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Judge { Judge(allowed: allowed) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) { context.coordinator.allowed = allowed }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let x = Double(pan.translation(in: pan.view).x)
        switch pan.state {
        case .began, .changed: moved(x)
        case .ended: ended(x, Double(pan.velocity(in: pan.view).x))
        case .cancelled, .failed: ended(0, 0)
        default: break
        }
    }

    @MainActor final class Judge: NSObject, UIGestureRecognizerDelegate {
        var allowed: (CGPoint, Double) -> Bool

        init(allowed: @escaping (CGPoint, Double) -> Bool) { self.allowed = allowed }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let now = view {
                if let scroll = now as? UIScrollView, scroll.isScrollEnabled, scroll.contentSize.width > scroll.bounds.width + 1 { return false }
                view = now.superview
            }
            return true
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let speed = pan.velocity(in: pan.view), at = pan.location(in: pan.view), way = pan.translation(in: pan.view)
            return abs(speed.x) > abs(speed.y) * 1.2 && allowed(CGPoint(x: at.x - way.x, y: at.y - way.y), Double(speed.x))
        }

        /// Listan väntar med att rulla tills det är klart att det inte är ett svep.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other.view is UIScrollView }
    }
}
