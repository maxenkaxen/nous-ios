import SwiftUI

/// Vad som ska ritas just nu, och var.
struct Cue: Equatable {
    var motif: Motif
    var frame: Frame
    var touch = false
    /// Ritas streck för streck från början i stället för att formas om ur förra motivet.
    var written = false
}

/// Håller reda på när motiven byttes och flyttades. Allt annat räknas fram ur tiden i varje bildruta.
struct Director {
    private var now: Cue?
    private var was: Cue?
    private var start = Date.now
    private var born = Date.now
    private var changed = Date.now
    private var hidden: Date?
    private var from: Frame?
    private var moved = Date.now
    /// Motivet som tonar bort medan ett nytt ritas.
    private var gone: (cue: Cue, at: Date)?
    static let writing = 2.8

    mutating func show(_ cue: Cue?, at date: Date) {
        guard let cue else {
            if hidden == nil { hidden = date }
            return
        }
        guard let old = now, hidden == nil else {
            (now, was, hidden, from, born, changed) = (cue, nil, nil, nil, date, date)
            return
        }
        if old.motif != cue.motif, cue.written {
            (gone, was, from, born, changed) = ((old, date), nil, nil, date, date)
        } else if old.motif != cue.motif || old.touch != cue.touch {
            (was, changed) = (old, date)
            // Omformningen flyttar redan linjerna till den nya platsen.
            from = nil
        } else if old.frame != cue.frame {
            // Samma motiv på en ny plats, till exempel när tangentbordet kommer upp: glid dit.
            (from, moved) = (place(at: date), date)
        }
        now = cue
    }

    private func place(at date: Date) -> Frame? {
        guard let now, let from else { return now?.frame }
        let m = Ease.smooth(date.timeIntervalSince(moved) / 0.35)
        return Frame(x: Ease.lerp(from.x, now.frame.x, m), y: Ease.lerp(from.y, now.frame.y, m), width: Ease.lerp(from.width, now.frame.width, m))
    }

    /// Det gamla motivet på väg bort, och det nya.
    func scenes(at date: Date, calm: Bool, thickness: Double) -> [ArtScene] {
        var out: [ArtScene] = []
        if let gone, !calm {
            let fade = 1 - date.timeIntervalSince(gone.at) / 0.4
            if fade > 0 {
                var scene = ArtScene(motif: gone.cue.motif, frame: gone.cue.frame, opacity: fade, thickness: thickness)
                scene.moment = Moment(time: date.timeIntervalSince(start), open: 1, touch: gone.cue.touch ? 1 : nil)
                out.append(scene)
            }
        }
        if let scene = scene(at: date, calm: calm, thickness: thickness) { out.append(scene) }
        return out
    }

    private func scene(at date: Date, calm: Bool, thickness: Double) -> ArtScene? {
        guard let now else { return nil }
        let fade = hidden.map { 1 - date.timeIntervalSince($0) / 0.35 } ?? 1
        guard fade > 0, !(calm && hidden != nil) else { return nil }
        var scene = ArtScene(motif: now.motif, frame: calm ? now.frame : place(at: date) ?? now.frame, opacity: fade, thickness: thickness)
        if calm {
            scene.moment = Moment(time: 1, open: 1, touch: now.touch ? 1 : nil)
            return scene
        }
        let since = date.timeIntervalSince(changed)
        scene.show = date.timeIntervalSince(born) / (now.written ? Self.writing : 1.5)
        if now.written { scene.spread = 2.4 }
        scene.moment = Moment(time: date.timeIntervalSince(start), open: (since - (was == nil ? 0.2 : 0.5)) / 1.7, touch: now.touch ? Ease.clamp(since / 0.7) : nil)
        if let was {
            scene.previous = (was.motif, was.frame, was.touch ? 1 : nil)
            scene.progress = since / 1.25
        }
        return scene
    }
}

/// Den levande teckningen. Står stilla när rörelser är avstängda och pausar när appen inte syns.
struct ArtView: View {
    let cue: Cue?
    var thickness = 1.45
    @State private var director = Director()
    @State private var lively = true
    @State private var gone = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let calm = reduce || still
        // Full fart medan något händer, halv fart i vila så att telefonen inte blir varm.
        TimelineView(.animation(minimumInterval: lively ? 1 / 60 : 1 / 30, paused: phase == .background || gone || (calm && !lively))) { context in
            Canvas { canvas, _ in
                for scene in director.scenes(at: context.date, calm: calm, thickness: thickness) {
                    for ink in scene.shapes() { canvas.draw(ink) }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: cue, initial: true) { director.show(cue, at: .now) }
        .task(id: cue) {
            gone = false
            lively = true
            try? await Task.sleep(for: .seconds(cue == nil ? 0.5 : cue?.written == true ? Director.writing + 0.4 : 2.2))
            guard !Task.isCancelled else { return }
            lively = false
            gone = cue == nil
        }
    }
}

extension EnvironmentValues {
    /// Linjerna i vila, för skärmbilder som ska jämföras med design/skarmar.
    @Entry var stillArt = false
}

// MARK: Platsen

/// Lediga ytan där en stor teckning får vara. Teckningen fyller platsen och krymper med den.
struct ArtSlot: View {
    let motif: Motif
    var touch = false
    var written = false

    /// Hur stor del av skärmens bredd motivet får ta.
    private var share: Double {
        switch motif {
        case .hands: 1
        case .lant, .icar: 0.88
        case .shell: 0.8
        case .comp: 0.64
        case .think: 0.52
        }
    }

    var body: some View {
        let drawing = Gallery.shared.drawings[motif]
        Color.clear
            .aspectRatio((drawing?.width ?? 1) / (drawing?.height ?? 1), contentMode: .fit)
            .containerRelativeFrame(.horizontal) { width, _ in width * share }
            .anchorPreference(key: SlotKey.self, value: .bounds) { Slot(motif: motif, touch: touch, written: written, bounds: $0) }
            .accessibilityHidden(true)
    }
}

private struct Slot {
    let motif: Motif
    let touch: Bool
    let written: Bool
    let bounds: Anchor<CGRect>
}

private struct SlotKey: PreferenceKey {
    static let defaultValue: Slot? = nil
    static func reduce(value: inout Slot?, nextValue: () -> Slot?) { value = value ?? nextValue() }
}

extension View {
    /// Ritar teckningen bakom innehållet, på den plats en `ArtSlot` lämnar. Samma vy hela tiden, så att motiven kan formas om till varandra.
    func artBehind() -> some View {
        backgroundPreferenceValue(SlotKey.self) { slot in
            GeometryReader { proxy in
                ArtView(cue: slot.flatMap { slot in
                    let r = proxy[slot.bounds], ratio = (Gallery.shared.drawings[slot.motif]).map { $0.width / $0.height } ?? 1
                    // Platsen kan vara bredare än motivet när höjden tar slut. Är den för låg göms teckningen.
                    let width = min(Double(r.width), Double(r.height) * ratio)
                    guard r.height > 84 else { return nil }
                    return Cue(motif: slot.motif, frame: Frame(x: r.midX, y: r.midY, width: width), touch: slot.touch, written: slot.written)
                })
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.13), .init(color: .black, location: 0.87), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                }
            }
        }
    }
}

/// Händerna som liten symbol.
struct Mark: View {
    var body: some View {
        Canvas { canvas, size in
            let scene = ArtScene(motif: .hands, frame: Frame(x: size.width / 2, y: size.height / 2, width: size.width), thickness: 1.15)
            for ink in scene.shapes() { if case .fill = ink { canvas.draw(ink) } }
        }
        .frame(width: 54, height: 24)
        .accessibilityHidden(true)
    }
}

extension GraphicsContext {
    func draw(_ ink: Ink) {
        func round(_ c: Point, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
        func cg(_ p: Point) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        switch ink {
        case .glow(let center, let radius, let opacity):
            let gradient = Gradient(stops: [
                .init(color: Look.glow.opacity(0.36 * opacity), location: 0),
                .init(color: Look.glow.opacity(0.13 * opacity), location: 0.45),
                .init(color: Look.glow.opacity(0), location: 1)
            ])
            fill(round(center, radius), with: .radialGradient(gradient, center: cg(center), startRadius: 0, endRadius: radius))
        case .fill(let points, let opacity):
            var path = Path()
            path.addLines(points.map(cg))
            path.closeSubpath()
            fill(path, with: .color(Look.line.opacity(opacity)))
        case .dot(let center, let radius, let opacity):
            fill(round(center, radius), with: .color(Look.line.opacity(opacity)))
        case .dashed(let from, let to, let opacity):
            var path = Path()
            path.move(to: cg(from))
            path.addLine(to: cg(to))
            stroke(path, with: .color(Look.line.opacity(opacity)), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1, 5]))
        case .pearl(let center, let radius, let opacity):
            fill(round(center, radius), with: .color(Look.back.opacity(opacity)))
            stroke(round(center, radius), with: .color(Look.line.opacity(opacity)), lineWidth: 1.3)
        }
    }
}
