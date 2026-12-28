import SwiftUI

/// Färgerna ur UPPDRAG.md. Appen har bara mörkt läge.
enum Look {
    static let back = Color(hex: 0x3B0B17)
    static let text = Color(hex: 0xFCEDE8)
    static let muted = Color(hex: 0xD8AFAD)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
