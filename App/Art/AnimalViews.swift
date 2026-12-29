import SwiftUI

/// Ett djur som lever: läser, blinkar, ser sig om eller sover. Första gången ritas det ett streck i taget.
struct AnimalView: View {
    let animal: Animal
    var mood = Gaze.Mood.awake
    var size = 62.0
    var weight = 1.7
    var drawn = false
    @State private var born = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let calm = reduce || still, seed = Double(Animal.allCases.firstIndex(of: animal) ?? 0)
        TimelineView(.animation(minimumInterval: 1 / 24, paused: calm || phase == .background || (mood == .asleep && !drawn))) { context in
            Canvas { canvas, _ in
                guard let beast = Beast.all[animal] else { return }
                let time = context.date.timeIntervalSinceReferenceDate, age = context.date.timeIntervalSince(born)
                let show = drawn && !calm ? age / 1.3 : 1, gaze = calm ? Gaze.rest(mood) : Gaze.at(time, mood, seed: seed)
                let ink = GraphicsContext.Shading.color(Look.line)
                for shape in beast.body(size: size, weight: weight, show: show) { canvas.fill(Path(shape, at: .zero), with: ink) }
                // Ögonen öppnas när resten är ritat.
                guard show >= 0.8 else { return }
                for shape in beast.eyes(size: size, weight: weight, gaze: gaze) { canvas.fill(Path(shape, at: .zero), with: ink) }
                for dot in beast.dots(size: size, gaze: gaze) { canvas.fill(Path(ellipseIn: CGRect(x: dot.x - dot.radius, y: dot.y - dot.radius, width: 2 * dot.radius, height: 2 * dot.radius)), with: ink) }
            }
        }
        .frame(width: size, height: size)
        .onChange(of: animal) { born = .now }
        .accessibilityHidden(true)
    }
}

/// Djuret i en ring. En bit av ringen går runt medan det jobbar, och hela är ritad när det är klart.
struct RingedAnimal: View {
    let animal: Animal
    let mood: Gaze.Mood
    var done = false
    var size = 66.0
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
            AnimalView(animal: animal, mood: mood, size: size * 0.66, weight: size > 90 ? 2 : 1.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension Bot {
    var mood: Gaze.Mood {
        switch state {
        case .working: .working
        case .asking: .asking
        case .done: .awake
        case .waiting, .resting: .asleep
        }
    }

    var word: (text: String, color: Color) {
        switch state {
        case .working: ("Jobbar", Look.accent)
        case .asking: ("Fråga", Look.warning)
        case .done: ("Klar", Look.good)
        case .waiting: ("Sover", Look.muted)
        case .resting: ("Vilar", Look.muted)
        }
    }
}
