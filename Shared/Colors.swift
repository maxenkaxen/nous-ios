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
