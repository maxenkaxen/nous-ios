import SwiftUI

struct ChatPage: View {
    @Environment(Store.self) private var store
    @FocusState private var writing: Bool
    @State private var quill = Quill()
    @Environment(\.accessibilityReduceMotion) private var calm

    private enum Face: Equatable { case fresh, waiting, lost, talk }

    private var face: Face {
        if let turn = store.turn, store.shown.count == 1, turn.stage != .answering, turn.text.isEmpty { return .waiting }
        if store.lost[store.current] != nil, store.shown.count == 1 { return .lost }
        if store.isEmpty { return store.offline ? .lost : .fresh }
        return .talk
    }

    var body: some View {
        VStack(spacing: 0) {
            ChatHeader()
            ZStack {
                switch face {
                case .fresh: FreshView(writing: writing)
                case .waiting: WaitingView()
                case .lost: LostView()
                case .talk: Transcript(quill: quill)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            if let notice = store.notice { NoticeRow(text: notice) }
            if face != .lost { Composer(writing: $writing) }
        }
        .animation(.smooth(duration: 0.35), value: face)
        .animation(.smooth(duration: 0.35), value: writing)
        .animation(.smooth(duration: 0.25), value: store.notice)
        .onChange(of: store.current) { writing = false }
        .onChange(of: store.turn?.ask.id) { _, new in if new != nil { follow(from: 0) } }
        .onChange(of: store.current) { follow(from: store.turn?.text.count ?? 0) }
        .task(id: quill.chat) { await write() }
        .task { if Demo.page == .skriver { writing = true } }
    }

    private func follow(from count: Int) {
        if store.turn == nil || calm { quill.stop() } else { quill.start(store.current, from: count) }
    }

    /// Pennan följer svaret och skriver klart även efter att servern är färdig.
    private func write() async {
        var before = Date.now
        while let chat = quill.chat, chat == store.current, !Task.isCancelled {
            let now = Date.now, text = store.turn?.text ?? (store.shown.last?.role == .nous ? store.shown.last?.text : nil) ?? ""
            if quill.write(total: text.count, seconds: now.timeIntervalSince(before)), store.turn == nil { return quill.stop() }
            before = now
            try? await Task.sleep(for: .seconds(1 / 30))
        }
    }
}

private struct NoticeRow: View {
    @Environment(Store.self) private var store
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Text(text).font(.ink(.note)).foregroundStyle(Look.warning).frame(maxWidth: .infinity, alignment: .leading)
            RoundButton(label: "Stäng", icon: .close) { store.clearNotice() }
        }
        .padding(.leading, 24)
        .padding(.trailing, 16)
    }
}

/// Rubriken, med vem som svarar och om kopplingen fungerar.
struct ChatHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store

    private var title: String { store.chat?.title ?? (store.mode == .kod ? "Kod" : "Nous") }

    private var status: (color: Color, text: String) {
        switch store.link {
        case .ok: (Look.good, store.chosen.map { "\($0.name) · \($0.place)" } ?? "Ansluten")
        case .retrying: (Look.warning, "Återansluter")
        case .lost: (Look.warning, "Ingen kontakt")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            RoundButton(label: "Chattar", icon: .menu, kind: .ring) { model.drawer = true }
            VStack(spacing: 2) {
                Text(title).font(.ink(.title)).foregroundStyle(Look.text).lineLimit(1).accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    Circle().fill(status.color).frame(width: 7, height: 7).accessibilityHidden(true)
                    Text(status.text).font(.ink(.tiny)).foregroundStyle(Look.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            RoundButton(label: "Ny chatt", icon: .new, kind: .ring) { store.startNew() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

private struct FreshView: View {
    @Environment(Store.self) private var store
    let writing: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ArtSlot(motif: store.mode == .kod ? .comp : .hands).layoutPriority(1).padding(.bottom, writing ? 12 : 36)
            Headline(store.mode == .kod ? "Vad ska vi bygga?" : "Vad behöver du\nhjälp med?")
                .scaleEffect(writing ? 0.8 : 1)
                .padding(.horizontal, 20)
                .layoutPriority(2)
            Spacer(minLength: 0)
            if store.mode == .chat, !writing, let latest = store.chats.first {
                Button { Task { await store.open(latest.id) } } label: {
                    HStack(spacing: 6) {
                        Text("Fortsätt med").foregroundStyle(Look.muted)
                        Text(latest.title).foregroundStyle(Look.text).lineLimit(1)
                        Icon(.next, size: 15).foregroundStyle(Look.text)
                    }
                    .font(.ink(.note))
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
            }
        }
    }
}

/// Första frågan: då är skärmen ändå tom, och teckningen får vara stor.
private struct WaitingView: View {
    @Environment(Store.self) private var store

    private var motif: Motif {
        switch store.turn?.stage {
        case .touching: store.mode == .kod ? .comp : .hands
        case .searching: .lant
        default: .think
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let question = store.shown.first { Bubble(message: question).lineLimit(8).padding(.top, 12).layoutPriority(3) }
            Spacer(minLength: 40)
            ArtSlot(motif: motif, touch: store.turn?.stage == .touching && store.mode == .chat, written: motif == .think || motif == .lant).layoutPriority(1)
            Status(stage: store.turn?.stage).padding(.top, 24).layoutPriority(2)
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 16)
    }

    private struct Status: View {
        let stage: Turn.Stage?

        var body: some View {
            VStack(spacing: 5) {
                if let title = stage?.title, !title.isEmpty { Written(title, size: 42, dots: true) }
                if case .searching(let what) = stage, !what.isEmpty {
                    Text(what).font(.ink(.note)).foregroundStyle(Look.muted).lineLimit(2).multilineTextAlignment(.center)
                }
            }
            .frame(minHeight: 56, alignment: .top)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
        }
    }
}

extension Turn.Stage {
    var title: String {
        switch self {
        case .touching: ""
        case .thinking: "Tänker"
        case .searching: "Söker på nätet"
        case .answering: "Svarar"
        }
    }
}

private struct LostView: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @State private var trying = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ArtSlot(motif: .icar).layoutPriority(1).padding(.bottom, 28)
            VStack(spacing: 14) {
                Headline("Tappade kontakten")
                Text("Nous når inte servern.\nKolla att telefonen har internet och att Tailscale är på.")
                    .lineSpacing(1)
                    .foregroundStyle(Look.muted)
                    .multilineTextAlignment(.center)
            }
            .layoutPriority(2)
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                MainButton(title: trying ? "Försöker" : "Försök igen") {
                    if store.lost[store.current] != nil { return store.redo() }
                    trying = true
                    Task { await store.refresh(); trying = false }
                }
                .disabled(trying)
                Button("Läs gamla chattar") { model.drawer = true }.foregroundStyle(Look.text).frame(minHeight: 44)
            }
            .layoutPriority(2)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}
