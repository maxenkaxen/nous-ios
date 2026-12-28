import SwiftUI

@main
struct NousApp: App {
    var body: some Scene {
        WindowGroup {
            EmptyPage()
                .preferredColorScheme(.dark)
                // Appen är på svenska även om telefonen är på engelska.
                .environment(\.locale, Locale(identifier: "sv_SE"))
        }
    }
}

/// Det tomma skalet. Visar vilket bygge som ligger på telefonen och hur länge det går att öppna,
/// så att det syns om installationen och förnyelsen från servern fungerar.
struct EmptyPage: View {
    @ScaledMetric(relativeTo: .largeTitle) private var title = 40.0

    var body: some View {
        ZStack {
            Look.back.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("Nous")
                    .font(.system(size: title, weight: .medium))
                    .tracking(-0.034 * title)
                    .foregroundStyle(Look.text)
                VStack(spacing: 4) {
                    Text("Bygge \(Signing.build)")
                    if let text = Signing.text { Text("Öppnas till \(text)") }
                }
                .font(.body)
                .foregroundStyle(Look.muted)
            }
            .multilineTextAlignment(.center)
            .padding(24)
        }
    }
}
