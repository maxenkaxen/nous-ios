import SwiftUI

/// Färgerna. Appen har bara mörkt läge. Kontrasten är räknad för dagsljus: brödtext minst 8:1, skrivfältets kant över 3:1.
enum Look {
    static let back = Color(hex: 0x3B0B17)
    static let menu = Color(hex: 0x300811)
    static let card = Color(hex: 0x571B29)
    static let edge = Color(hex: 0xB9767F)
    static let bubble = Color(hex: 0x8C2B43)
    static let bubbleText = Color.white
    static let text = Color(hex: 0xFFF9F7)
    static let muted = Color(hex: 0xEBD0CC)
    static let accent = Color(hex: 0xF4D3C8)
    static let line = Color(hex: 0xF0C6B8)
    static let glow = Color(hex: 0xF09A7C)
    static let divider = Color(hex: 0xFFDED6).opacity(0.22)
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
                .background(Look.accent, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(Press())
    }
}

struct RoundButton: View {
    let label: String
    let icon: String
    var color = Look.text
    var fill: Color = .clear
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(fill, in: .circle)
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
