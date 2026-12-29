import SwiftUI

/// En rubrik som skrivs när sidan visas.
struct Headline: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Written(text, size: 54)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityAddTraits(.isHeader)
    }
}

struct MainButton: View {
    let title: String
    /// Hur mycket av strecket runt knappen som har ritats.
    var show = 1.0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.ink(.title))
                .foregroundStyle(Look.back)
                .frame(maxWidth: .infinity, minHeight: 58)
                .pen(29, fill: Look.accent, start: 0.55, weight: 2.3, seed: 1, show: show)
                .contentShape(.capsule)
        }
        .buttonStyle(Press())
    }
}

struct RoundButton: View {
    enum Kind { case plain, ring, solid, main }

    let label: String
    let icon: Sign
    var kind = Kind.plain
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon(icon)
                .foregroundStyle(kind == .main ? Look.back : Look.text)
                .frame(width: 44, height: 44)
                .background {
                    if kind != .plain {
                        Color.clear
                            .pen(21, fill: kind == .main ? Look.accent : kind == .solid ? Look.card : nil, start: 0.3, weight: kind == .main ? 2.1 : 1.6, seed: kind == .main ? 2 : 4)
                            .padding(1)
                    }
                }
                .contentShape(.circle)
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
    }
}

/// Chatt och Bottar. Den ljusa ytan ligger bakom den valda och följer med fingret när man sveper.
struct Tabs: View {
    /// 0 är Chatt och 1 är Bottar.
    let at: Double
    let choose: (Mode) -> Void
    private let gap = 6.0

    var body: some View {
        words
            .foregroundStyle(Look.text)
            // Orden är ljusa utanför den ljusa ytan och mörka på den, även när den är halvvägs.
            .mask { Rectangle().padding(-8).overlay { spot.blendMode(.destinationOut) }.compositingGroup() }
            .background { place(Color.clear.pen(22, fill: Look.accent, start: 0.6, weight: 1.9, seed: 3)) }
            .overlay { words.foregroundStyle(Look.back).mask { spot } }
            .accessibilityHidden(true)
            .overlay {
                HStack(spacing: gap) {
                    button("Chatt", .chat, on: at < 0.5)
                    button("Bottar", .bot, on: at >= 0.5)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .sensoryFeedback(.selection, trigger: at >= 0.5)
    }

    private var words: some View {
        HStack(spacing: gap) {
            ForEach(["Chatt", "Bottar"], id: \.self) { Text($0).font(.ink(.title)).frame(maxWidth: .infinity, minHeight: 44) }
        }
    }

    /// Lika stor som färgen i den ljusa ytan, som ligger tre punkter vid sidan av strecket.
    private var spot: some View { place(RoundedRectangle(cornerRadius: 22).offset(x: 3, y: 3)) }

    private func place(_ shape: some View) -> some View {
        GeometryReader { proxy in
            let width = max(0, (proxy.size.width - gap) / 2)
            shape.frame(width: width).offset(x: at * (width + gap))
        }
    }

    private func button(_ title: String, _ mode: Mode, on: Bool) -> some View {
        Button { choose(mode) } label: { Color.clear.contentShape(.rect) }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct Press: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!enabled ? 0.45 : configuration.isPressed ? 0.6 : 1)
    }
}
