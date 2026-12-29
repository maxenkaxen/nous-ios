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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.ink(.title))
                .foregroundStyle(Look.back)
                .frame(maxWidth: .infinity, minHeight: 58)
                .pen(29, fill: Look.accent, start: 0.55, weight: 2.3, seed: 1)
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

/// Sektionerna. Den valda är fylld, så att det syns var man är.
struct Tabs: View {
    let chosen: Mode
    let choose: (Mode) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach([Mode.chat, .kod, .bot], id: \.self) { mode in
                let on = mode == chosen
                Button { choose(mode) } label: {
                    Text(mode.name)
                        .font(.ink(.title))
                        .foregroundStyle(on ? Look.back : Look.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { if on { Color.clear.pen(22, fill: Look.accent, start: 0.6, weight: 1.9, seed: 3) } }
                        .contentShape(.rect)
                }
                .buttonStyle(Press())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sensoryFeedback(.selection, trigger: chosen)
    }
}

extension Mode {
    var name: String {
        switch self {
        case .chat: "Chatt"
        case .kod: "Kod"
        case .bot: "Bottar"
        }
    }
}

struct Press: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!enabled ? 0.45 : configuration.isPressed ? 0.6 : 1)
    }
}
