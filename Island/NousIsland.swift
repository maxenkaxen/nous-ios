import ActivityKit
import SwiftUI
import WidgetKit

@main
struct NousIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NousActivity.self) { context in
            LockCard(context: context)
                .padding(16)
                .widgetURL(context.attributes.link)
                .activityBackgroundTint(Look.card)
                .activitySystemActionForegroundColor(Look.text)
        } dynamicIsland: { context in
            let state = context.state, animal = context.attributes.animal, since = context.attributes.since
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Figure(animal: animal, since: since, working: state.answer == nil).frame(width: 46, height: 46).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if state.answer == nil { Elapsed(since: since).foregroundStyle(Look.muted).padding(.trailing, 6) }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.title).font(.ink(.title)).foregroundStyle(Look.text).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    // Ön har en högsta höjd och klipper det som inte får plats, så hjälparna är mindre här och texten kortare.
                    let crew = state.answer == nil && !state.helpers.isEmpty
                    VStack(alignment: .leading, spacing: 6) {
                        Text(state.answer ?? state.doing).font(.ink(.body)).foregroundStyle(Look.text).lineLimit(crew ? 1 : 3).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading).contentTransition(.opacity)
                        if crew { Crew(helpers: state.helpers, size: 32) }
                    }
                    .padding(.horizontal, 10)
                }
            } compactLeading: {
                Figure(animal: animal, since: since, working: state.answer == nil).frame(width: 29, height: 29)
            } compactTrailing: {
                Text(state.answer == nil ? Self.short(state.doing) : state.needs ? "Fråga" : "Klar")
                    .font(.ink(.small))
                    .foregroundStyle(state.needs ? Look.warning : Look.text)
                    .lineLimit(1)
                    .frame(maxWidth: 76)
            } minimal: {
                Figure(animal: animal, since: since, working: state.answer == nil).frame(width: 27, height: 27)
            }
            .widgetURL(context.attributes.link)
        }
    }

    /// Ön har plats för ett ord: "Söker: vädret" blir "Söker".
    static func short(_ doing: String) -> String { doing.split(whereSeparator: { " :".contains($0) }).first.map(String.init) ?? "Tänker" }
}

private struct Elapsed: View {
    let since: Date

    var body: some View {
        Text(timerInterval: since...since.addingTimeInterval(7200), countsDown: false)
            .font(.ink(.small))
            .multilineTextAlignment(.trailing)
            .frame(width: 60, alignment: .trailing)
    }
}

private struct LockCard: View {
    let context: ActivityViewContext<NousActivity>

    var body: some View {
        let state = context.state
        HStack(alignment: .top, spacing: 14) {
            Figure(animal: context.attributes.animal, since: context.attributes.since, working: state.answer == nil).frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(context.attributes.title).font(.ink(.title)).lineLimit(1)
                    Spacer()
                    if state.answer == nil { Elapsed(since: context.attributes.since).foregroundStyle(Look.muted) }
                }
                Text(state.answer ?? state.doing).font(.ink(.note)).lineLimit(4).foregroundStyle(state.answer == nil ? Look.muted : Look.text).contentTransition(.opacity)
                if state.answer == nil { Crew(helpers: state.helpers).padding(.top, 8) }
            }
        }
        .foregroundStyle(Look.text)
    }
}

/// Hjälparna. Den som är klar har en hel ring runt sig.
private struct Crew: View {
    let helpers: [Bool]
    var size = 40.0

    var body: some View {
        if !helpers.isEmpty {
            HStack(spacing: 16) {
                ForEach(Array(helpers.prefix(6).enumerated()), id: \.offset) { n, done in
                    let animal = Animal.allCases[n % Animal.allCases.count]
                    ZStack {
                        if done { DoneRing().fill(Look.good) } else { Circle().stroke(Look.line.opacity(0.3), lineWidth: 1) }
                        ZStack {
                            AnimalShape(animal: animal, part: .body, weight: 1.2)
                            AnimalShape(animal: animal, part: .eyes(Gaze(y: done ? 0 : 0.6)), weight: 1.2)
                        }
                        .foregroundStyle(Look.line)
                        .frame(width: size * 0.68, height: size * 0.68)
                    }
                    .frame(width: size, height: size)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(helpers.filter { $0 }.count) av \(helpers.count) hjälpare är klara")
        }
    }
}

/// Djuret som läser, eller pennan som krumelurar för en vanlig chatt. Ön får inte rita fritt,
/// så varje steg är en egen bild som visas i sin tur, se `Blink`.
private struct Figure: View {
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.accessibilityReduceMotion) private var calm
    let animal: Animal?
    let since: Date
    let working: Bool

    private static let looks = [Gaze(x: -0.9, y: 0.6), Gaze(x: -0.3, y: 0.6), Gaze(x: 0.3, y: 0.6), Gaze(x: 0.9, y: 0.6)]

    var body: some View {
        GeometryReader { area in
            let size = min(area.size.width, area.size.height), weight = 0.7 + size * 0.02
            ZStack {
                if let animal {
                    AnimalShape(animal: animal, part: .body, weight: weight)
                    if working { Flipbook(count: Self.looks.count, still: 1, since: since, size: size, moves: moves) { AnimalShape(animal: animal, part: .eyes(Self.looks[$0]), weight: weight) } } else { AnimalShape(animal: animal, part: .eyes(Gaze()), weight: weight) }
                } else if working {
                    Flipbook(count: 12, still: 11, since: since, size: size, moves: moves) { Doodle(show: Double($0 + 1) / 12, weight: weight * 1.3) }
                } else {
                    Doodle(show: 1, weight: weight * 1.3)
                }
            }
            .foregroundStyle(Look.line)
            .frame(width: size, height: size)
            .frame(width: area.size.width, height: area.size.height)
        }
        .accessibilityHidden(true)
    }

    private var moves: Bool { !dimmed && !calm && Blink.works }
}

/// Bilderna i tur och ordning, ett varv på två sekunder.
private struct Flipbook<Page: View>: View {
    let count: Int
    /// Bilden som visas när inget får röra sig.
    let still: Int
    let since: Date
    let size: Double
    let moves: Bool
    @ViewBuilder let page: (Int) -> Page

    var body: some View {
        if moves {
            let step = 2 / Double(count)
            ForEach(0..<count, id: \.self) { n in
                // Bilderna går omlott en aning, så att linjen aldrig blinkar till. En bild får synas högst en sekund.
                page(n)
                    .mask { Blink(start: since.addingTimeInterval(Double(n) * step - 4), size: size * 1.2) }
                    .mask { Blink(start: since.addingTimeInterval(Double(n + 1) * step - 4.97), size: size * 1.2) }
            }
        } else {
            page(still)
        }
    }
}

/// En ruta som syns varannan sekund, räknat från `start`. Det är en tidräknare i ett typsnitt där jämna siffror är fyllda
/// och udda är tomma. Tidräknare är det enda som går av sig självt här. Två rutor på varandra ger ett kort fönster.
private struct Blink: View {
    static let works = UIFont(name: "NousBlink", size: 12) != nil
    let start: Date
    let size: Double

    var body: some View {
        // Bara den sista siffran får plats, resten hamnar utanför till vänster.
        Text(timerInterval: start...start.addingTimeInterval(8 * 3600), countsDown: false)
            .font(.custom("NousBlink", fixedSize: size))
            .lineLimit(1)
            .multilineTextAlignment(.trailing)
            .contentTransition(.identity)
            .frame(width: size * 7, height: size, alignment: .trailing)
            .frame(width: size, height: size, alignment: .trailing)
            .clipped()
    }
}

private extension Path {
    /// Bara punkterna som syns. Hela ön skickas till iOS som en fil, och blir den för stor visas den inte alls.
    init(lean points: [Point], at origin: CGPoint) { self.init(Pen.lean(points), at: origin) }
}

/// Ringen runt en hjälpare som är klar.
private struct DoneRing: Shape {
    func path(in rect: CGRect) -> Path { Path(lean: Pen.ring(width: rect.width, height: rect.height, radius: rect.height / 2, start: 0.1, weight: 1.9, seed: 2), at: rect.origin) }
}

private struct AnimalShape: Shape {
    enum Part { case body, eyes(Gaze) }

    let animal: Animal
    let part: Part
    let weight: Double

    func path(in rect: CGRect) -> Path {
        guard let beast = Beast.all[animal] else { return Path() }
        let size = min(rect.width, rect.height)
        var path = Path()
        switch part {
        case .body: for shape in beast.body(size: size, weight: weight) { path.addPath(Path(lean: shape, at: rect.origin)) }
        case .eyes(let gaze):
            for shape in beast.eyes(size: size, weight: weight, gaze: gaze) { path.addPath(Path(lean: shape, at: rect.origin)) }
            for dot in beast.dots(size: size, gaze: gaze) { path.addEllipse(in: CGRect(x: rect.minX + dot.x - dot.radius, y: rect.minY + dot.y - dot.radius, width: 2 * dot.radius, height: 2 * dot.radius)) }
        }
        return path
    }
}

/// Pennans krumelur, samma tanke som i appen medan Nous börjar tänka.
private struct Doodle: Shape {
    let show: Double
    let weight: Double

    func path(in rect: CGRect) -> Path {
        let points = (0...90).map { n in
            let t = Double(n) / 90, a = t * 3 * 2 * .pi - .pi / 2
            return Point(x: rect.width * (0.2 + 0.6 * t + 0.13 * cos(a)), y: rect.height * (0.5 + 0.2 * sin(a)))
        }
        return Path(lean: Pen.outline(points, show: show) { t in 0.4 + (weight - 0.4) * Ease.smooth(t / 0.1) * Ease.smooth((1 - t) / 0.25) }, at: rect.origin)
    }
}
