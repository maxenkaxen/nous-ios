import SwiftUI

/// Ett djur som lever: läser, blinkar, ser sig om eller sover. Första gången ritas det ett streck i taget.
struct AnimalView: View {
    let animal: Animal
    var mood = Gaze.Mood.awake
    var size = 62.0
    var weight = 1.7
    var drawn = false
    /// Så länge väntar pennan, när flera djur ritas efter varandra.
    var wait = 0.0
    @State private var born = Date.now
    @State private var settled = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let calm = reduce || still, seed = Double(Animal.allCases.firstIndex(of: animal) ?? 0)
        TimelineView(.animation(minimumInterval: 1 / 24, paused: calm || phase == .background || (mood == .asleep && (settled || !drawn)))) { context in
            Canvas { canvas, _ in
                guard let beast = Beast.all[animal] else { return }
                let time = context.date.timeIntervalSinceReferenceDate, age = context.date.timeIntervalSince(born)
                let show = drawn && !calm && !settled ? (age - wait) / 1.3 : 1, gaze = calm ? Gaze.rest(mood) : Gaze.at(time, mood, seed: seed)
                let ink = GraphicsContext.Shading.color(Look.line)
                for shape in beast.body(size: size, weight: weight, show: show) { canvas.fill(Path(shape, at: .zero), with: ink) }
                // Ögonen öppnas när resten är ritat.
                guard show >= 0.8 else { return }
                for shape in beast.eyes(size: size, weight: weight, gaze: gaze) { canvas.fill(Path(shape, at: .zero), with: ink) }
                for dot in beast.dots(size: size, gaze: gaze) { canvas.fill(Path(ellipseIn: CGRect(x: dot.x - dot.radius, y: dot.y - dot.radius, width: 2 * dot.radius, height: 2 * dot.radius)), with: ink) }
            }
        }
        .frame(width: size, height: size)
        .task(id: animal) {
            guard drawn else { return }
            (born, settled) = (.now, false)
            try? await Task.sleep(for: .seconds(wait + 1.4))
            if !Task.isCancelled { settled = true }
        }
        .accessibilityHidden(true)
    }
}

/// Små z som stiger från den som sover. I en dröm blir de ett moln med en stjärna i.
struct Snore: View {
    var dreaming = false
    var weight = 1.7
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let calm = reduce || still
        TimelineView(.animation(minimumInterval: 1 / 15, paused: calm || phase == .background)) { context in
            Canvas { canvas, area in
                let time = calm ? 1.2 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600), w = Double(area.width), h = Double(area.height)
                func ink(_ shape: [Point], _ opacity: Double = 1) { canvas.fill(Path(shape, at: .zero), with: .color(Look.line.opacity(opacity))) }
                if dreaming {
                    let bob = sin(time * 1.1) * h * 0.03
                    ink(Pen.cloud(Point(x: w * 0.56, y: h * 0.38 + bob), width: w * 0.86, height: h * 0.6, weight: weight))
                    for (n, dot) in [(0.42, 0.82, 0.07), (0.3, 0.94, 0.04)].enumerated() {
                        let r = w * dot.2, y = h * dot.1 + sin(time * 1.1 - Double(n + 1) * 0.6) * h * 0.02
                        canvas.stroke(Path(ellipseIn: CGRect(x: w * dot.0 - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Look.line), lineWidth: weight * 0.6)
                    }
                    ink(Pen.star(Point(x: w * 0.56, y: h * 0.38 + bob), h * (0.13 + 0.035 * sin(time * 2.3))), 0.75 + 0.25 * sin(time * 2.3))
                } else {
                    for n in 0..<3 {
                        let p = (time / 4.2 + Double(n) / 3).truncatingRemainder(dividingBy: 1)
                        let middle = Point(x: w * (0.16 + 0.62 * p + 0.05 * sin(p * 9)), y: h * (0.9 - 0.78 * p))
                        ink(Pen.snooze(middle, size: h * (0.13 + 0.17 * p), weight: weight), min(1, 1.5 * sin(p * .pi)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Djuret som bot: sover den syns det.
struct BotAnimal: View {
    let bot: Bot
    var size = 58.0
    var weight = 1.7
    var drawn = false
    var wait = 0.0
    /// Någon pratar med den just nu.
    var stirred = false

    var body: some View {
        let mood = bot.mood(stirred: stirred)
        AnimalView(animal: bot.animal, mood: mood, size: size, weight: weight, drawn: drawn, wait: wait)
            .overlay(alignment: .topTrailing) {
                if mood == .asleep { Snore(dreaming: bot.state == .dreaming, weight: weight * 0.85).frame(width: size * 0.46, height: size * 0.46).offset(x: size * (bot.state == .dreaming ? 0.23 : 0.2), y: -size * (bot.state == .dreaming ? 0.16 : 0.12)).transition(.opacity) }
            }
            .animation(.smooth(duration: 0.4), value: mood)
    }
}

/// Djuret i en ring. En bit av ringen går runt medan det jobbar, och hela är ritad när det är klart.
struct RingedAnimal: View {
    let animal: Animal
    let mood: Gaze.Mood
    var done = false
    var size = 66.0
    var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still

    var body: some View {
        ZStack {
            if done {
                PenRing(radius: size / 2, start: 0.1, weight: 2.3, seed: 2).fill(Look.accent)
            } else {
                Circle().stroke(Look.line.opacity(0.18), lineWidth: 1)
                if mood == .working {
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduce || still)) { context in
                        PenRing(radius: size / 2, start: 0.02, weight: 2.3, seed: 2, show: 0.3).fill(Look.accent)
                            .rotationEffect(.degrees(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.6) / 2.6 * 360))
                    }
                }
            }
            AnimalView(animal: animal, mood: mood, size: size * 0.66, weight: size > 90 ? 2 : 1.5, drawn: drawn)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension Bot {
    func mood(stirred: Bool = false) -> Gaze.Mood {
        switch state {
        case .working: .working
        case .asking: .asking
        default: sleeps() && !stirred ? .asleep : .awake
        }
    }

    var word: (text: String, color: Color) {
        switch state {
        case .working: ("Jobbar", Look.accent)
        case .asking: ("Fråga", Look.warning)
        case .done: ("Klar", Look.good)
        case .dreaming: ("Drömmer", Look.line)
        case .waiting, .resting: (sleeps() ? "Sover" : "Vaken", Look.muted)
        }
    }
}
