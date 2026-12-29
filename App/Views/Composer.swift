import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// Skrivfältet. Ser likadant ut på alla skärmar: texten överst, knapparna under.
struct Composer: View {
    @Environment(Store.self) private var store
    @FocusState.Binding var writing: Bool
    @State private var picking = false

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 4) {
            if !store.files.isEmpty { FileRow() }
            TextField("", text: $store.draft, prompt: Text(store.mode == .kod ? "Beskriv vad du vill ha" : "Skriv till Nous").foregroundStyle(Look.muted), axis: .vertical)
                .lineLimit(1...6)
                .focused($writing)
                .foregroundStyle(Look.text)
                .tint(Look.accent)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .frame(minHeight: 40)
                .accessibilityLabel("Meddelande")
            HStack(spacing: 8) {
                RoundButton(label: "Bifoga fil", icon: .plus) { picking = true }
                Button { store.web.toggle() } label: {
                    HStack(spacing: 7) {
                        Icon(.lantern, size: 19)
                        Text("Nätet")
                    }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(store.web ? Look.back : Look.text)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .pen(18, fill: store.web ? Look.accent : nil, start: 0.6, weight: store.web ? 1.8 : 1.4, seed: 3)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(Press())
                .accessibilityLabel("Sök på nätet")
                .accessibilityAddTraits(store.web ? .isSelected : [])
                Spacer(minLength: 0)
                if store.turn == nil {
                    RoundButton(label: "Skicka", icon: .up, kind: .main) {
                        writing = false
                        store.send()
                    }
                    .disabled(!store.canSend)
                } else {
                    RoundButton(label: "Stoppa", icon: .stop, kind: .main) { store.stop() }
                }
            }
        }
        .padding(8)
        .pen(30, fill: Look.card, start: 0.55, weight: writing ? 2.8 : 2.2, seed: 1)
        .contentShape(.rect)
        .onTapGesture { writing = true }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(.selection, trigger: store.web)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.text, .sourceCode, .json, .pdf], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls { attach(url) }
        }
    }

    private func attach(_ url: URL) {
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let text: String?
        if url.pathExtension.lowercased() == "pdf" {
            text = size > 30_000_000 ? nil : PDFDocument(url: url)?.string
        } else {
            guard size <= Attachment.limit else { return store.tell("\(name) är för stor. Tillsammans får filerna vara högst 200 kB text.") }
            text = try? String(contentsOf: url, encoding: .utf8)
        }
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return store.tell("\(name) har ingen text som går att läsa.") }
        store.attach(Attachment(name: name, text: text))
    }
}

private struct FileRow: View {
    @Environment(Store.self) private var store

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(store.files, id: \.name) { file in
                    Button { store.files.removeAll { $0.name == file.name } } label: {
                        HStack(spacing: 6) {
                            Text(file.name).lineLimit(1)
                            Icon(.close, size: 12)
                        }
                        .font(.footnote)
                        .foregroundStyle(Look.text)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                    }
                    .accessibilityLabel("Ta bort \(file.name)")
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollIndicators(.hidden)
    }
}
