import SwiftUI

/// Typsnitten. All text i appen är skriven för hand, också koden. Storlekarna följer telefonens textstorlek.
extension Font {
    enum Ink: Double {
        case tiny = 17, small = 19, label = 21, note = 21.5, body = 23, title = 25

        fileprivate var style: Font.TextStyle {
            switch self {
            case .tiny: .caption
            case .small: .footnote
            case .label: .subheadline
            case .note: .callout
            case .body: .body
            case .title: .headline
            }
        }
    }

    /// Handstilen är smal och låg, så talen är större än i systemets typsnitt men texten upplevs lika stor.
    static func ink(_ ink: Ink) -> Font { .custom(ink == .title ? "Caveat-Bold" : "Caveat-Regular", size: ink.rawValue, relativeTo: ink.style) }
    static let inkCode = Font.custom("MonaspaceRadon-Regular", size: 14.5, relativeTo: .subheadline)
}

/// Ger all text luft i kanterna. Handstilen lutar, och annars klipps den sista bokstaven på raden.
struct Roomy: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 9) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout { context.draw(line) }
    }
}

/// Text som skrivs streck för streck med samma penna som teckningarna.
struct Written: View {
    let text: String
    var centered = true
    /// Punkter efter texten som skrivs om och om igen medan något pågår.
    var dots = false
    /// Så länge väntar pennan innan den börjar skriva, första gången texten visas.
    var wait = 0.0
    var color = Look.pen
    @ScaledMetric private var size: Double
    @State private var born = Date.now
    @State private var done = false
    @State private var first = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.stillArt) private var still
    @Environment(\.scenePhase) private var phase

    init(_ text: String, size: Double, centered: Bool = true, dots: Bool = false, wait: Double = 0) {
        self.text = text
        self.centered = centered
        self.dots = dots
        self.wait = wait
        _born = State(initialValue: .now + wait)
        _size = ScaledMetric(wrappedValue: size, relativeTo: .title)
    }

    var body: some View {
        if let script = Script(text, size: size, centered: centered, dots: dots) {
            let calm = reduce || still
            TimelineView(.animation(minimumInterval: done ? 1 / 30 : 1 / 60, paused: calm || phase == .background || (done && !dots))) { context in
                Canvas { canvas, area in
                    // Får texten inte plats på bredden skrivs den mindre.
                    let fit = min(1, area.width / script.width), age = context.date.timeIntervalSince(born)
                    canvas.scaleBy(x: fit, y: fit)
                    for shape in script.shapes(show: calm || done ? 1 : age / script.time) { canvas.fill(Path(shape, at: .zero), with: .color(color)) }
                    for n in 0..<script.dots {
                        let dot = script.dot(n, after: age - script.time)
                        canvas.fill(Path(dot.shape, at: .zero), with: .color(color.opacity(calm ? 1 : dot.opacity)))
                    }
                }
            }
            .aspectRatio(script.width / script.height, contentMode: .fit)
            .frame(maxWidth: script.width)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement()
            .accessibilityLabel(text.replacingOccurrences(of: "\n", with: " "))
            .task(id: text) {
                let pause = first ? wait : 0
                (born, done, first) = (.now + pause, false, false)
                try? await Task.sleep(for: .seconds(pause + script.time + 0.05))
                if !Task.isCancelled { done = true }
            }
        } else {
            Text(text).font(.custom("Caveat-Regular", fixedSize: size)).foregroundStyle(color).multilineTextAlignment(centered ? .center : .leading)
        }
    }
}
