import SwiftUI

// Skapad av verktyg/faglar.mjs ur web/lib/former.js. Ändra där i stället.

/// En stilla fågel, för Dynamic Island och låsskärmen där webbsidan inte får rita.
struct Bird: Shape {
    let name: String

    static let all: [String: String] = [
        "korp": "M1 23C1.8 12.5 6.2 3 14.2 2.2C17.2 1.9 19.7 2.9 21.3 4.7C25.8 4.7 30 7.2 31.2 12.6C28.4 11.2 25.6 11.2 22.9 12.3C22.4 15 21 17.2 18.6 18.8C14 21.8 7.8 22.8 1 23ZM17.4 6C16.654 6 16.05 6.604 16.05 7.35C16.05 8.096 16.654 8.7 17.4 8.7C18.146 8.7 18.75 8.096 18.75 7.35C18.75 6.604 18.146 6 17.4 6Z",
        "duva": "M5 44C5 31 13 27 14.5 18C15.8 10 21 6 27 6C33 6 37.3 9.8 38 15.2L45 19L38 21.6C37.8 26 40.5 30 41.5 35C42.2 39 42 44 42 44ZM29.5 11C28.285 11 27.3 11.985 27.3 13.2C27.3 14.415 28.285 15.4 29.5 15.4C30.715 15.4 31.7 14.415 31.7 13.2C31.7 11.985 30.715 11 29.5 11Z",
        "gok": "M4 44C5 27 12 7 25 7C31 7 35 9.5 36.5 13.5C41 13.3 45 15.5 47 20C43.5 18.8 40 19.2 36.5 21C36 29 37 36 35 44ZM10 32.5L30 29L30 31.8L9.2 35.4ZM8.6 39L31 35.2L31 38L8 42ZM28.5 11.6C27.285 11.6 26.3 12.585 26.3 13.8C26.3 15.015 27.285 16 28.5 16C29.715 16 30.7 15.015 30.7 13.8C30.7 12.585 29.715 11.6 28.5 11.6Z",
        "hackspett": "M8 44C8 35 12 29 12 22L2 11L15 12C18 8 22 6 27 7C31 7.8 33.5 10.5 34.2 14.5L48 18L34.2 21.5C33.8 29 36 36 34 44ZM26.5 12.3C25.285 12.3 24.3 13.285 24.3 14.5C24.3 15.715 25.285 16.7 26.5 16.7C27.715 16.7 28.7 15.715 28.7 14.5C28.7 13.285 27.715 12.3 26.5 12.3Z",
        "uggla": "M7 5C12 9 17 10 24 10C31 10 36 9 41 5C43 13 44 21 44 29C44 39 36 44 24 44C12 44 4 39 4 29C4 21 5 13 7 5ZM15.5 15.6C11.965 15.6 9.1 18.465 9.1 22C9.1 25.535 11.965 28.4 15.5 28.4C19.035 28.4 21.9 25.535 21.9 22C21.9 18.465 19.035 15.6 15.5 15.6ZM15.5 19.2C13.954 19.2 12.7 20.454 12.7 22C12.7 23.546 13.954 24.8 15.5 24.8C17.046 24.8 18.3 23.546 18.3 22C18.3 20.454 17.046 19.2 15.5 19.2ZM32.5 15.6C28.965 15.6 26.1 18.465 26.1 22C26.1 25.535 28.965 28.4 32.5 28.4C36.035 28.4 38.9 25.535 38.9 22C38.9 18.465 36.035 15.6 32.5 15.6ZM32.5 19.2C30.954 19.2 29.7 20.454 29.7 22C29.7 23.546 30.954 24.8 32.5 24.8C34.046 24.8 35.3 23.546 35.3 22C35.3 20.454 34.046 19.2 32.5 19.2ZM24 25.5L27.5 30L24 36L20.5 30Z",
        "skata": "M3 44C4 25 12 7 25 7C31 7 35 9.8 36.2 14.3L46.5 18.5L36.2 21.5C36 29 40 35 40 44ZM17 44C16.5 36 22 30.5 30.5 30.5C33 34 34.5 39 34.5 44ZM28.5 11.8C27.285 11.8 26.3 12.785 26.3 14C26.3 15.215 27.285 16.2 28.5 16.2C29.715 16.2 30.7 15.215 30.7 14C30.7 12.785 29.715 11.8 28.5 11.8Z",
        "larka": "M7 44C7 33 13 28 14 20L10 5L21.5 9.5C24 8 28.5 7.8 31.5 10.3C34 12.3 35 15 35.2 17.5L44 21.5L34.8 24C34.5 30 38.5 36 38 44ZM26.8 14.3C25.585 14.3 24.6 15.285 24.6 16.5C24.6 17.715 25.585 18.7 26.8 18.7C28.015 18.7 29 17.715 29 16.5C29 15.285 28.015 14.3 26.8 14.3Z",
        "stork": "M10 44C10 34 17 31 17 21C17 12 21 6 27.5 6C32 6 34.8 8.8 35.5 12.5L48 27L32.8 20.5C30 24 31 29 34 34C36 38 36 44 36 44ZM27.5 10.6C26.285 10.6 25.3 11.585 25.3 12.8C25.3 14.015 26.285 15 27.5 15C28.715 15 29.7 14.015 29.7 12.8C29.7 11.585 28.715 10.6 27.5 10.6Z"
    ]

    func path(in rect: CGRect) -> Path {
        // Korpen är bredare och ritad i en egen ruta, som i designen.
        let korp = Self.all[name] == nil || name == "korp", box = korp ? CGSize(width: 32, height: 24) : CGSize(width: 48, height: 48)
        let scale = min(rect.width / box.width, rect.height / box.height), left = rect.midX - box.width * scale / 2, top = rect.midY - box.height * scale / 2
        return Self.read(Self.all[name] ?? Self.all["korp"]!).applying(CGAffineTransform(translationX: left, y: top).scaledBy(x: scale, y: scale))
    }

    /// M, L, C och Z med fasta mått.
    static func read(_ text: String) -> Path {
        var path = Path()
        var rest = text[...]
        while let kind = rest.popFirst() {
            let end = rest.firstIndex(where: \.isLetter) ?? rest.endIndex, n = rest[..<end].split(separator: " ").compactMap { Double($0) }
            rest = rest[end...]
            func at(_ i: Int) -> CGPoint { CGPoint(x: n[i], y: n[i + 1]) }
            switch (kind, n.count) {
            case ("M", 2): path.move(to: at(0))
            case ("L", 2): path.addLine(to: at(0))
            case ("C", 6): path.addCurve(to: at(4), control1: at(0), control2: at(2))
            default: path.closeSubpath()
            }
        }
        return path
    }
}

extension Color {
    /// Färgen som sidan skriver den, till exempel #7FE0B4.
    init(hex: String) {
        let value = UInt32(hex.drop { $0 == "#" }, radix: 16) ?? 0xF4F4F4
        self.init(.sRGB, red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
