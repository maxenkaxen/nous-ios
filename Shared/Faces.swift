import SwiftUI
import WidgetKit

/// Samma färger och typsnitt som sidorna i `web/`.
enum Look {
    static let card = Color(hex: "#000000"), field = Color(hex: "#1C1C1C"), text = Color(hex: "#F4F4F4"), body = Color(hex: "#ECECEC"), muted = Color(hex: "#A6A6A6")
    static func font(_ size: Double, _ weight: Font.Weight = .regular) -> Font { .custom("Schibsted Grotesk", fixedSize: size).weight(weight) }
}

// Widgetarna. Prickarna är Hugins egna, som i chatten. Allt är vitt på svart, så att det går att läsa även när iOS tonar om hemskärmen.

/// Den lilla på hemskärmen: ett tryck ger en ny fråga.
struct SmallFace: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Swarm().fill(Look.text).frame(width: 58, height: 58).padding(.leading, -5)
            Spacer(minLength: 0)
            Text("Vad undrar du?").font(Look.font(21, .semibold)).foregroundStyle(Look.text).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// Den breda på hemskärmen: samma fält som i appen, med samtalet till höger.
struct WideFace: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Swarm().fill(Look.text).frame(width: 40, height: 40).padding(.leading, -3)
                Text("Hugin").font(Look.font(21, .semibold)).foregroundStyle(Look.text)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Link(destination: Door.ny.link) {
                    Text("Fråga vad som helst")
                        .font(Look.font(17)).foregroundStyle(Look.muted).lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                        .background { Capsule().fill(Look.field) }
                }
                Link(destination: Door.prata.link) {
                    // Vågen är ett hål i cirkeln. Då syns den även när iOS gör allt i en enda färg.
                    ZStack {
                        Circle().fill(Look.text)
                        Image(systemName: "waveform").font(.system(size: 21, weight: .semibold)).blendMode(.destinationOut)
                    }
                    .compositingGroup()
                    .frame(width: 54, height: 54)
                    .accessibilityLabel("Prata med Hugin")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// Den runda på låsskärmen.
struct RingFace: View {
    let door: Door

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if door == .prata { Image(systemName: "waveform").font(.system(size: 25, weight: .semibold)) } else { Swarm().padding(9) }
        }
        .accessibilityLabel(door == .prata ? "Prata med Hugin" : "Ny fråga till Hugin")
    }
}
