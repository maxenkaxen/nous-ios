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
        HStack(spacing: gap) {
            tab("Chatt", .chat, on: at < 0.5)
            tab("Bottar", .bot, on: at >= 0.5)
        }
        .background {
            GeometryReader { proxy in
                let width = max(0, (proxy.size.width - gap) / 2)
                Color.clear.pen(22, fill: Look.accent, start: 0.6, weight: 1.9, seed: 3).frame(width: width).offset(x: at * (width + gap))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sensoryFeedback(.selection, trigger: at >= 0.5)
    }

    private func tab(_ title: String, _ mode: Mode, on: Bool) -> some View {
        Button { choose(mode) } label: {
            Text(title)
                .font(.ink(.title))
                .foregroundStyle(on ? Look.back : Look.text)
                .animation(.smooth(duration: 0.15), value: on)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct Press: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!enabled ? 0.45 : configuration.isPressed ? 0.6 : 1)
    }
}
