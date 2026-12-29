import SwiftUI

struct WelcomePage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            ArtSlot(motif: .shell).layoutPriority(1).padding(.bottom, 30)
            VStack(spacing: 14) {
                Headline("Hej, jag är Nous")
                Text("Ställ en fråga,\nså tar vi det därifrån.")
                    .font(.system(.body))
                    .lineSpacing(5)
                    .foregroundStyle(Look.muted)
                    .multilineTextAlignment(.center)
            }
            .layoutPriority(2)
            Spacer(minLength: 0)
            MainButton(title: "Kom igång") { model.start() }.layoutPriority(2)
        }
        .padding(.bottom, 14)
        .padding(.horizontal, 24)
    }
}

/// Klistra in länken från servern. Koden byts mot en nyckel som bara finns i telefonens nyckelring.
struct PairPage: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            ArtSlot(motif: .hands, touch: model.pairing).layoutPriority(1).padding(.horizontal, -24).padding(.bottom, 12)
            VStack(spacing: 14) {
                Headline("Koppla ihop oss")
                Text("Klistra in länken från din server.\nDen gäller en gång.")
                    .foregroundStyle(Look.muted)
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    TextField("", text: $model.link, prompt: Text("https://…/?kod=").foregroundStyle(Look.muted))
                        .focused($focused)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { connect() }
                        .foregroundStyle(Look.text)
                        .accessibilityLabel("Länk till servern")
                    PasteButton(payloadType: String.self) { texts in
                        guard let text = texts.first else { return }
                        Task { @MainActor in model.link = text }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.capsule)
                    .tint(Look.bubble)
                }
                .padding(.leading, 20)
                .padding(.trailing, 8)
                .frame(minHeight: 58)
                .background(Look.card, in: .capsule)
                .overlay { Capsule().strokeBorder(focused ? Look.accent : Look.edge, lineWidth: 1.5) }
                if let fault = model.pairingFault {
                    Label(fault, systemImage: "exclamationmark.circle").font(.callout).foregroundStyle(Look.warning).fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(2)
            Spacer(minLength: 0)
            VStack(spacing: 4) {
                MainButton(title: model.pairing ? "Kopplar ihop" : "Koppla ihop") { connect() }.disabled(model.pairing || model.link.isEmpty)
                Button("Tillbaka") { model.cancelPairing() }.foregroundStyle(Look.text).frame(minHeight: 44)
            }
            .layoutPriority(2)
        }
        .padding(.horizontal, 24)
        .animation(.smooth, value: model.pairingFault)
    }

    private func connect() {
        focused = false
        Task { await model.pair() }
    }
}
