import SwiftUI

struct ChatPage: View {
    @Environment(Store.self) private var store
    @FocusState private var writing: Bool
    @State private var quill = Quill()
    @Environment(\.accessibilityReduceMotion) private var calm

    private enum Face: Equatable { case fresh, waiting, lost, talk, bots }

    private var face: Face {
        if store.bot != nil { return .talk }
        if store.mode == .bot { return .bots }
        if let turn = store.turn, store.shown.count == 1, turn.stage != .answering, turn.text.isEmpty, turn.helpers.isEmpty { return .waiting }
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
                case .bots: BotsPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .contentShape(.rect)
            // Tryck eller dra nedåt ovanför skrivfältet tar ner tangentbordet. Knappar och länkar fungerar som vanligt.
            .simultaneousGesture(TapGesture().onEnded { writing = false }, isEnabled: writing)
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { if $0.translation.height > 40, abs($0.translation.width) < 60 { writing = false } }, isEnabled: writing && face != .talk)
            if let notice = store.notice { NoticeRow(text: notice) }
            if face != .lost, face != .bots { Composer(writing: $writing) }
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

    private var title: String { store.bot?.name ?? store.chat?.title ?? (store.mode == .chat ? "Nous" : store.mode.name) }

    private var status: (color: Color, text: String) {
        switch store.link {
        case .ok where store.bot != nil: (store.bot?.word.color ?? Look.good, store.bot?.role ?? "")
        case .ok where store.mode == .bot && !store.bots.isEmpty: (store.bots.contains { $0.state == .asking } ? Look.warning : Look.good, summary)
        case .ok: (Look.good, store.chosen.map { "\($0.name) · \($0.place)" } ?? "Ansluten")
        case .retrying: (Look.warning, "Återansluter")
        case .lost: (Look.warning, "Ingen kontakt")
        }
    }

    /// Hur många bottar som gör något eller vill något.
    private var summary: String {
        let working = store.bots.filter { $0.state == .working }.count, asking = store.bots.filter { $0.state == .asking }.count
        let parts = [working > 0 ? "\(working) jobbar" : nil, asking > 0 ? "\(asking) vill dig något" : nil].compactMap { $0 }
        return parts.isEmpty ? "Alla är klara" : parts.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 12) {
            if store.bot != nil { RoundButton(label: "Alla bottar", icon: .back, kind: .ring) { store.startNew(.bot) } } else { RoundButton(label: "Chattar", icon: .menu, kind: .ring) { model.drawer = true } }
            VStack(spacing: 2) {
                Text(title).font(.ink(.title)).foregroundStyle(Look.text).lineLimit(1).accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    Circle().fill(status.color).frame(width: 7, height: 7).accessibilityHidden(true)
                    Text(status.text).font(.ink(.tiny)).foregroundStyle(Look.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            if let bot = store.bot {
                RoundButton(label: "Om \(bot.name)", icon: .memory, kind: .ring) { model.looking = bot.id }
            } else if store.mode == .bot {
                RoundButton(label: "Skapa en bot", icon: .plus, kind: .ring) { model.making = true }
            } else {
                RoundButton(label: store.mode == .kod ? "Nytt projekt" : "Ny chatt", icon: .new, kind: .ring) { store.startNew(store.mode) }
            }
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
        let projects = store.chats(in: .kod).prefix(3)
        VStack(spacing: 0) {
            if !writing { Tabs(chosen: store.mode) { store.startNew($0) }.padding(.horizontal, 24).padding(.top, 8).layoutPriority(3) }
            Spacer(minLength: 0)
            ArtSlot(motif: store.mode == .kod ? .comp : .hands).padding(.top, store.mode == .kod && !writing ? 18 : 0).layoutPriority(1).padding(.bottom, writing ? 12 : store.mode == .kod ? 20 : 36)
            if store.mode == .kod, !projects.isEmpty, !writing {
                Projects(chats: Array(projects)).layoutPriority(2)
            } else {
            Headline(store.mode == .kod ? "Vad ska vi bygga?" : "Vad behöver du\nhjälp med?")
                .scaleEffect(writing ? 0.8 : 1)
                .padding(.horizontal, 20)
                .layoutPriority(2)
            }
            Spacer(minLength: 0)
            if store.mode == .chat, !writing, let latest = store.chats(in: .chat).first {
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

/// De senaste kodprojekten. Resten finns i listan.
private struct Projects: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    let chats: [Chat]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Dina projekt").foregroundStyle(Look.muted).accessibilityAddTraits(.isHeader)
                Spacer()
                if store.chats(in: .kod).count > chats.count {
                    Button("Visa alla") { model.drawer = true }.foregroundStyle(Look.accent).frame(minHeight: 44)
                }
            }
            .font(.ink(.label))
            .frame(minHeight: 44)
            ForEach(chats) { chat in
                Button { Task { await store.open(chat.id) } } label: {
                    HStack(spacing: 14) {
                        Icon(.code, size: 22).foregroundStyle(Look.accent)
                        Text(chat.title).font(.ink(.title)).foregroundStyle(Look.text).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(store.turns[chat.id] == nil ? chat.when() : "Skriver").font(.ink(.small)).foregroundStyle(store.turns[chat.id] == nil ? Look.muted : Look.good)
                    }
                    .frame(minHeight: 56)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
                if chat.id != chats.last?.id { PenLine(weight: 1.2).fill(Look.pen.opacity(0.7)).frame(height: 3) }
            }
        }
        .padding(.horizontal, 28)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
                if let title = stage?.title, !title.isEmpty { Written(title, size: 42, dots: true, wait: stage?.pause ?? 0) }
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
    /// Ordet skrivs först när krumeluren blir till en teckning. Kommer svaret innan dess behövs det inte.
    var pause: Double { if case .searching = self { 0 } else { Director.doodling } }

    var title: String {
        switch self {
        case .touching: ""
        case .thinking: "Tänker"
        case .searching: "Söker på nätet"
        case .diving: "Djupdyker"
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
