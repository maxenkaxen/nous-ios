import PDFKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Skrivfältet. Ser likadant ut på alla skärmar: texten överst, knapparna under.
struct Composer: View {
    @Environment(Store.self) private var store
    @FocusState.Binding var writing: Bool
    @State private var picking = false
    @State private var choosing = false
    @State private var shooting = false
    @State private var chosen: [PhotosPickerItem] = []

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 4) {
            if !store.files.isEmpty || !store.photos.isEmpty { Waiting() }
            TextField("", text: $store.draft, prompt: Text(hint).foregroundStyle(Look.muted), axis: .vertical)
                .lineLimit(1...6)
                .focused($writing)
                .foregroundStyle(Look.text)
                .tint(Look.accent)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .frame(minHeight: 40)
                .accessibilityLabel("Meddelande")
            HStack(spacing: 8) {
                // Ett tryck öppnar kameran. Håll inne för att välja en bild eller en fil.
                Menu {
                    Button("Ta bild", systemImage: "camera") { shoot() }
                    Button("Välj bild", systemImage: "photo") { choosing = true }
                    Button("Välj fil", systemImage: "doc") { picking = true }
                } label: {
                    Icon(.camera, size: 25).foregroundStyle(Look.text).frame(width: 48, height: 44).contentShape(.rect)
                } primaryAction: { shoot() }
                .accessibilityLabel("Kamera")
                .accessibilityHint("Håll inne för att välja en bild eller en fil")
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
        .photosPicker(isPresented: $choosing, selection: $chosen, maxSelectionCount: Photo.most, matching: .images)
        .onChange(of: chosen) { _, items in
            guard !items.isEmpty else { return }
            chosen = []
            Task { for item in items { await attach(try? await item.loadTransferable(type: Data.self)) } }
        }
        .fullScreenCover(isPresented: $shooting) {
            Camera { data in
                shooting = false
                if let data { Task { await attach(data) } }
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.text, .sourceCode, .json, .pdf], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls { attach(url) }
        }
    }

    private var hint: String {
        if let bot = store.bot { return "Skriv till " + bot.name }
        return store.mode == .kod && store.isEmpty ? "Vad ska vi bygga?" : "Skriv till Nous"
    }

    private func shoot() {
        // I simulatorn finns ingen kamera.
        guard Camera.exists else { choosing = true; return }
        guard !Camera.refused else { return store.tell("Nous får inte använda kameran. Slå på den i telefonens inställningar, eller håll inne kameraknappen och välj en bild.") }
        shooting = true
    }

    private func attach(_ data: Data?) async {
        guard let data, let picture = await Shrink.jpeg(data) else { return store.tell("Bilden gick inte att läsa.") }
        store.attach(picture)
        // Frågan om bilden är nästa steg.
        writing = true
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
