import SwiftUI

/// Chatten, listan med bottar och en bots chatt, bredvid varandra.
struct ChatPage: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @FocusState private var writing: Bool
    @State private var quill = Quill()
    @Environment(\.accessibilityReduceMotion) private var calm

    /// Flikarna står kvar mellan en tom chatt och listan med bottar. I ett samtal behövs platsen till annat.
    private var tabbed: Bool { store.face(store.chatID) == .fresh && !writing }

    var body: some View {
        let pager = model.pager
        VStack(spacing: 0) {
            ChatHeader(spot: pager.heading, stirred: writing)
            ZStack(alignment: .top) {
                ForEach(pager.shown, id: \.self) { spot in
                    Sliding(spot: spot) { page(spot).frame(maxWidth: .infinity, maxHeight: .infinity) }.transition(.identity)
                }
                if tabbed || store.spot != .chat || pager.beside != nil { TabBar(stays: tabbed).transition(.opacity) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(Swipe { start, way in
                // Från vänsterkanten öppnas chattlistan, utom hos en bot. Där går man tillbaka.
                !writing && !model.drawer && pager.can(way) && (start.x >= 32 || store.spot == .bot)
            } moved: { pager.drag($0) } ended: { pager.drop($0, speed: $1, calm: calm) })
            .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { if $0 > 0 { pager.width = $0 } }
        }
        .animation(.smooth(duration: 0.35), value: writing)
        .animation(.smooth(duration: 0.35), value: tabbed)
        .onChange(of: store.current) { writing = false }
        .onChange(of: store.turn?.ask.id) { _, new in if new != nil { follow(from: 0) } }
        .onChange(of: store.current) { follow(from: store.turn?.text.count ?? 0) }
        .task(id: quill.chat) { await write() }
        .task { if Demo.page == .skriver { writing = true } }
    }

    @ViewBuilder private func page(_ spot: Spot) -> some View {
        switch spot {
        case .chat: TalkPage(id: store.chatID, quill: quill, writing: $writing)
        case .bots: BotsPage(drawn: model.pager.draws)
        case .bot: if let bot = store.bots.first(where: { $0.id == store.botID }) { TalkPage(id: bot.id, bot: bot, quill: quill, writing: $writing) }
        }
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

/// Flikarna ovanför sidorna. De ligger still mellan chatten och bottarna, och följer annars med listan ut.
private struct TabBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var calm
    /// Sidan med chatten har också flikar just nu.
    let stays: Bool

    var body: some View {
        let pager = model.pager, list = pager.place(.bots)
        Tabs(at: stays ? Ease.clamp(-pager.place(.chat) / pager.width) : 1) { pager.go($0 == .chat ? .chat : .bots, calm: calm) }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .modifier(Slide(x: stays ? min(0, list) : list))
    }
}

/// Lämnar plats åt flikarna.
struct TabSpace: View {
    var body: some View {
        // Samma höjd som flikarna, även med stor text.
        Text("Chatt").font(.ink(.title)).frame(maxWidth: .infinity, minHeight: 44).dynamicTypeSize(...DynamicTypeSize.accessibility1).padding(.top, 8).hidden()
    }
}

extension Store {
    enum Face: Equatable { case fresh, waiting, lost, talk }

    /// Hur en vanlig chatt ser ut just nu.
    func face(_ id: String) -> Face {
        let count = messages[id]?.count ?? 0
        if let turn = turns[id], count == 1, turn.stage != .answering, turn.text.isEmpty, turn.helpers.isEmpty { return .waiting }
        if lost[id] != nil, count == 1 { return .lost }
        if isEmpty(id) { return offline ? .lost : .fresh }
        return .talk
    }
}

/// En chatt med Nous eller med en bot.
private struct TalkPage: View {
    @Environment(Store.self) private var store
    let id: String
    var bot: Bot?
    let quill: Quill
    @FocusState.Binding var writing: Bool

    private var face: Store.Face { bot == nil ? store.face(id) : .talk }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch face {
                case .fresh: FreshView(id: id, writing: writing)
                case .waiting: WaitingView(id: id)
                case .lost: LostView()
                case .talk: Transcript(id: id, bot: bot, stirred: writing, quill: quill)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .contentShape(.rect)
            // Tryck eller dra nedåt ovanför skrivfältet tar ner tangentbordet. Knappar och länkar fungerar som vanligt.
            .simultaneousGesture(TapGesture().onEnded { writing = false }, isEnabled: writing)
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { if $0.translation.height > 40, abs($0.translation.width) < 60 { writing = false } }, isEnabled: writing && face != .talk)
            if let notice = store.notice { NoticeRow(text: notice) }
            if face != .lost { Composer(id: id, bot: bot, writing: $writing) }
        }
        .animation(.smooth(duration: 0.35), value: face)
        .animation(.smooth(duration: 0.25), value: store.notice)
        .task(id: bot?.id) {
            // Boten kan somna, drömma eller vakna medan man tittar.
            while bot != nil, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(store.bots.contains { $0.id == id && $0.state == .dreaming } ? 5 : 20))
                if !Task.isCancelled, store.visible, store.turns[id] == nil { await store.refresh() }
            }
        }
    }
}

struct NoticeRow: View {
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

/// Rubriken, med vem som svarar och om kopplingen fungerar. Hos en bot syns boten själv, och om den sover.
struct ChatHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var calm
    let spot: Spot
    /// Man skriver, och då är boten vaken.
    let stirred: Bool

    private var bot: Bot? { spot == .bot ? store.bot : nil }

    private var title: String {
        switch spot {
        case .chat: store.chats.first { $0.id == store.chatID }?.title ?? "Nous"
        case .bots: "Bottar"
        case .bot: bot?.name ?? ""
        }
    }

    private var status: (color: Color, text: String) {
        switch store.link {
        case .ok:
            if let bot { return (bot.word.color, stirred || store.turns[bot.id] != nil ? bot.role : bot.role + " · " + bot.word.text) }
            if spot == .bots, !store.bots.isEmpty { return (store.bots.contains { $0.state == .asking } ? Look.warning : Look.good, summary) }
            return (Look.good, store.chosen.map { "\($0.name) · \($0.place)" } ?? "Ansluten")
        case .retrying: return (Look.warning, "Återansluter")
        case .lost: return (Look.warning, "Ingen kontakt")
        }
    }

    /// Hur många bottar som gör något eller vill något.
    private var summary: String {
        let count = { (state: Bot.State) in store.bots.filter { $0.state == state }.count }
        let working = count(.working), asking = count(.asking), dreaming = count(.dreaming)
        let parts = [working > 0 ? "\(working) jobbar" : nil, asking > 0 ? "\(asking) vill dig något" : nil, dreaming > 0 ? "\(dreaming) drömmer" : nil].compactMap { $0 }
        return parts.isEmpty ? (store.bots.allSatisfy { $0.sleeps() } ? "Alla sover" : "Alla är klara") : parts.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 12) {
            if spot == .bot { RoundButton(label: "Alla bottar", icon: .back, kind: .ring) { model.pager.go(.bots, calm: calm) } } else { RoundButton(label: "Chattar", icon: .menu, kind: .ring) { model.drawer = true } }
            HStack(spacing: 14) {
                if let bot { BotAnimal(bot: bot, size: 40, weight: 1.4, stirred: stirred || store.turns[bot.id] != nil) }
                VStack(spacing: 2) {
                    Text(title).font(.ink(.title)).foregroundStyle(Look.text).lineLimit(1).accessibilityAddTraits(.isHeader)
                    HStack(spacing: 6) {
                        Circle().fill(status.color).frame(width: 7, height: 7).accessibilityHidden(true)
                        Text(status.text).font(.ink(.tiny)).foregroundStyle(Look.muted).lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity)
            .id(spot)
            .transition(.opacity)
            switch spot {
            case .chat: RoundButton(label: "Ny chatt", icon: .new, kind: .ring) { store.startNew() }
            case .bots: RoundButton(label: "Skapa en bot", icon: .plus, kind: .ring) { model.making = true }
            case .bot: RoundButton(label: "Om \(bot?.name ?? "boten")", icon: .memory, kind: .ring) { model.looking = bot?.id }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .animation(.smooth(duration: 0.2), value: spot)
    }
}

private struct FreshView: View {
    @Environment(Store.self) private var store
    let id: String
    let writing: Bool

    var body: some View {
        VStack(spacing: 0) {
            if !writing { TabSpace().layoutPriority(3) }
            Spacer(minLength: 0)
            ArtSlot(motif: .hands).layoutPriority(1).padding(.bottom, writing ? 12 : 36)
            Headline(Greeting.text(id))
                .scaleEffect(writing ? 0.8 : 1)
                .padding(.horizontal, 20)
                .layoutPriority(2)
            Spacer(minLength: 0)
            if !writing, let latest = store.chats.first {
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
    let id: String

    private var stage: Turn.Stage? { store.turns[id]?.stage }

    private var motif: Motif {
        switch stage {
        case .touching: .hands
        case .searching: .lant
        default: .think
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let question = store.messages[id]?.first { Bubble(message: question).lineLimit(8).padding(.top, 12).layoutPriority(3) }
            Spacer(minLength: 40)
            ArtSlot(motif: motif, touch: stage == .touching, written: motif == .think || motif == .lant).layoutPriority(1)
            Status(stage: stage).padding(.top, 24).layoutPriority(2)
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
