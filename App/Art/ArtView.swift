import SwiftUI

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
            try? await Task.sleep(for: .seconds(cue == nil ? 0.5 : cue?.written == true ? Director.doodling + Director.writing + 0.4 : 2.2))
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
        case .think, .doodle: 0.52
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
                Beside { ArtView(cue: slot.flatMap { slot in
                    let r = proxy[slot.bounds], ratio = (Gallery.shared.drawings[slot.motif]).map { $0.width / $0.height } ?? 1
                    // Platsen kan vara bredare än motivet när höjden tar slut. Är den för låg göms teckningen.
                    let width = min(Double(r.width), Double(r.height) * ratio)
                    guard r.height > 84 else { return nil }
                    return Cue(motif: slot.motif, frame: Frame(x: r.midX, y: r.midY, width: width), touch: slot.touch, written: slot.written)
                })
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.13), .init(color: .black, location: 0.87), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                } }
            }
        }
    }
}

/// Teckningen hör till sidan med chatten och följer med när den sveps åt sidan.
private struct Beside<Content: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: Content

    var body: some View { content.modifier(Slide(x: model.page == .chat ? model.pager.place(.chat) : 0).ignoredByLayout()) }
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
        case .pearl(let center, let radius, let opacity):
            fill(round(center, radius), with: .color(Look.back.opacity(opacity)))
            stroke(round(center, radius), with: .color(Look.line.opacity(opacity)), lineWidth: 1.3)
        }
    }
}
