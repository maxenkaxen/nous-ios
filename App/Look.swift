import SwiftUI

/// Färgerna. Appen har bara mörkt läge. Bakgrunden är nästan svart vin, så att bara det man själv skriver är riktigt rött.
enum Look {
    static let back = Color(hex: 0x1C080D)
    static let menu = Color(hex: 0x16060A)
    static let card = Color(hex: 0x30101A)
    /// Penndragen.
    static let pen = Color(hex: 0xFFF1EC)
    static let bubble = Color(hex: 0x741E34)
    static let bubbleText = Color.white
    static let text = Color(hex: 0xFFF9F7)
    static let muted = Color(hex: 0xEBD0CC)
    static let accent = Color(hex: 0xF4D3C8)
    static let line = Color(hex: 0xF0C6B8)
    static let glow = Color(hex: 0xF09A7C)
    static let good = Color(hex: 0xA9DDB0)
    static let warning = Color(hex: 0xFFBE7D)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct Headline: View {
    let text: String
    @ScaledMetric(relativeTo: .largeTitle) private var size = 40.0

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .medium))
            .tracking(-0.034 * size)
            .foregroundStyle(Look.text)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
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
                .font(.system(.headline, weight: .medium))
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

struct Press: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!enabled ? 0.45 : configuration.isPressed ? 0.6 : 1)
    }
}
