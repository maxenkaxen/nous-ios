import SwiftUI

/// Samtalet. Följer med nedåt när svaret växer, tills man själv bläddrar uppåt.
struct Transcript: View {
    @Environment(Store.self) private var store
    @State private var atEnd = true
    /// Falskt när man själv har bläddrat ifrån slutet.
    @State private var following = true
    /// Precis när samtalet öppnas mäts raderna om. Då ska slutet ändå hamna rätt.
    @State private var settling = true
    let id: String
    var bot: Bot?
    /// Man skriver till boten, och då är den vaken.
    var stirred = false
    let quill: Quill

    private struct Place: Equatable { let height: CGFloat, content: CGFloat, atEnd: Bool }

    private var shown: [Message] { store.messages[id] ?? [] }
    private var turn: Turn? { store.turns[id] }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    if let bot { BotTop(bot: bot, stirred: stirred) }
                    ForEach(shown) { message in
                        let last = message.id == shown.last?.id && turn == nil
                        switch message.role {
                        case .du: Bubble(message: message)
                        case .rutin: RoutineRow(message: message)
                        case .nous: Reply(chat: id, message: message, last: last, quill: last && quill.chat == id ? quill : nil)
                        }
                    }
                    if let turn {
                        // Söker den mitt i svaret ska det som redan står där vara kvar.
                        if !turn.text.isEmpty { AnswerView(text: quill.written(turn.text, in: id)).padding(.horizontal, 4) }
                        if turn.stage != .answering { Pending(stage: turn.stage, animal: bot?.animal) }
                        if !turn.helpers.isEmpty, turn.stage != .answering { HelperTree(helpers: turn.helpers, since: turn.since) }
                    } else if store.lost[id] != nil {
                        Fault(text: "Frågan kom inte fram.")
                    } else if let bot, !shown.isEmpty, !stirred {
                        TimelineView(.periodic(from: .now, by: 30)) { _ in if bot.sleeps() { SleepRow(bot: bot) } }
                    }
                    Color.clear.frame(height: 1).id("slut")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .scrollDismissesKeyboard(.interactively)
            .onScrollGeometryChange(for: Place.self) { Place(height: $0.containerSize.height, content: $0.contentSize.height, atEnd: $0.contentOffset.y + $0.containerSize.height > $0.contentSize.height - 80) } action: { old, new in
                atEnd = new.atEnd
                // Växer skrivfältet eller kommer tangentbordet upp ska slutet fortfarande synas.
                if following, old.height != new.height || (settling && old.content != new.content) { reader.scrollTo("slut", anchor: .bottom) }
            }
            .onScrollPhaseChange { old, new in
                if new == .interacting { following = false } else if new == .idle, old == .interacting || old == .decelerating { following = atEnd }
            }
            .task {
                try? await Task.sleep(for: .seconds(1))
                if following { reader.scrollTo("slut", anchor: .bottom) }
                settling = false
            }
            .onChange(of: quill.count) { if following { reader.scrollTo("slut", anchor: .bottom) } }
            .onChange(of: shown.count) { if following { reader.scrollTo("slut", anchor: .bottom) } }
            .onChange(of: turn?.text) { if following { reader.scrollTo("slut", anchor: .bottom) } }
            .onChange(of: turn?.ask.id) { _, new in
                // En ny fråga: ner till den, så att både den och det förra svaret syns.
                if new != nil { toEnd(reader) }
            }
            .overlay(alignment: .bottom) {
                if !following, !atEnd {
                    RoundButton(label: "Till slutet", icon: .down, kind: .solid) { toEnd(reader) }
                        .padding(.bottom, 10)
                        .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.2), value: following || atEnd)
        }
        .id(id)
    }

    private func toEnd(_ reader: ScrollViewProxy) {
        following = true
        withAnimation(.smooth) { reader.scrollTo("slut", anchor: .bottom) }
    }
}

/// En rutin som boten körde av sig själv.
private struct RoutineRow: View {
    let message: Message

    var body: some View {
        HStack(spacing: 8) {
            Icon(message.text == "Hörde av sig" || message.text == "Nyss skapad" ? .memory : .clock, size: 18)
            Text(message.text == "Nu" ? "Körde direkt" : message.text)
            Text(message.at.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE"))))
        }
        .font(.ink(.small))
        .foregroundStyle(Look.muted)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct Bubble: View {
    let message: Message
    @State private var drawn: Double
    @Environment(\.accessibilityReduceMotion) private var calm

    init(message: Message) {
        self.message = message
        // Strecket ritar upp sig runt en fråga som just skickades. Gamla frågor är redan färdigritade.
        _drawn = State(initialValue: message.at.timeIntervalSinceNow > -1 ? 0 : 1)
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if let photos = message.photos, !photos.isEmpty { PhotoStack(ids: photos) }
            if !message.text.isEmpty || message.files?.isEmpty == false { words }
        }
        .padding(.leading, 52)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .onAppear { if drawn < 1 { withAnimation(calm ? nil : .easeOut(duration: 0.8)) { drawn = 1 } } }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !message.text.isEmpty { Text(message.text) }
            if let files = message.files, !files.isEmpty {
                Label { Text(files.joined(separator: ", ")) } icon: { Icon(.file, size: 18) }.font(.ink(.small)).lineLimit(2)
            }
        }
        .lineSpacing(1)
        .foregroundStyle(Look.bubbleText)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .pen(24, fill: Look.bubble, start: 0.4, weight: 2.5, seed: Double(message.text.count % 7), show: drawn)
        .textSelection(.enabled)
        .accessibilityLabel("Du skrev: " + message.text)
    }
}

private struct Reply: View {
    @Environment(Store.self) private var store
    let chat: String
    let message: Message
    let last: Bool
    /// Pennan, om svaret fortfarande skrivs ut.
    var quill: Quill?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !message.text.isEmpty { AnswerView(text: quill?.written(message.text, in: chat) ?? message.text) }
            if quill == nil { after }
        }
        .padding(.horizontal, 4)
    }

    /// Det som hör till ett färdigt svar.
    @ViewBuilder private var after: some View {
        if let sources = message.sources, !sources.isEmpty { Sources(sources: sources) }
        ForEach(message.notes ?? [], id: \.self) { NoteRow(note: $0) }
        if let fault = message.fault { Fault(text: fault, retry: last && store.canRedo(chat)) }
        if message.stopped == true { Text("Du stoppade svaret.").font(.ink(.note)).foregroundStyle(Look.muted) }
        if !message.text.isEmpty {
            HStack(spacing: 0) {
                CopyButton(label: "Kopiera svaret", text: message.text)
                if last, message.fault == nil, store.canRedo(chat) { RoundButton(label: "Gör om", icon: .redo) { store.redo() } }
                Spacer()
                if let brain = message.brain { Text(brain).font(.ink(.tiny)).foregroundStyle(Look.muted) }
            }
            .padding(.leading, -13)
        } else if message.stopped == true, last, store.canRedo(chat) {
            RoundButton(label: "Gör om", icon: .redo) { store.redo() }.padding(.leading, -13)
        }
    }
}

private struct Sources: View {
    let sources: [Source]
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sources, id: \.self) { source in
                    if let url = URL(string: source.url), url.scheme == "https" || url.scheme == "http" {
                        Link(destination: url) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.title.isEmpty ? url.host() ?? source.url : source.title).foregroundStyle(Look.text).lineLimit(2)
                                Text(url.host() ?? "").font(.ink(.tiny)).foregroundStyle(Look.muted)
                            }
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Icon(.lantern, size: 19)
                Text(sources.count == 1 ? "Sökte på nätet, 1 källa" : "Sökte på nätet, \(sources.count) källor")
            }
            .foregroundStyle(Look.muted)
            .frame(minHeight: 36)
        }
        .font(.ink(.note))
        .tint(Look.muted)
    }
}

private struct Fault: View {
    @Environment(Store.self) private var store
    let text: String
    var retry = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { Text(text) } icon: { Icon(.warning, size: 20) }.foregroundStyle(Look.warning)
            if retry {
                Button("Försök igen") { store.redo() }.fontWeight(.medium).foregroundStyle(Look.accent).frame(minHeight: 44)
            }
        }
        .font(.ink(.note))
        .padding(.horizontal, 4)
    }
}

/// Vid följdfrågor: en liten rörlig teckning i flödet, så att det förra svaret går att läsa under tiden.
private struct Pending: View {
    let stage: Turn.Stage
    /// Boten som svarar, om det är en.
    var animal: Animal?

    private var motif: Motif { if case .searching = stage { .lant } else { .think } }

    var body: some View {
        HStack(spacing: 14) {
            if let animal { AnimalView(animal: animal, mood: .working, size: 72, weight: 1.9) } else {
            GeometryReader { proxy in
                let drawing = Gallery.shared.drawings[motif], ratio = (drawing?.width ?? 1) / (drawing?.height ?? 1)
                let width = Double(proxy.size.width), height = Double(proxy.size.height)
                ArtView(cue: Cue(motif: motif, frame: Frame(x: width / 2, y: height / 2, width: min(width, (height - 8) * ratio)), written: true), thickness: 1.2)
            }
            .frame(width: 72, height: 104)
            }
            VStack(alignment: .leading, spacing: 2) {
                Written(stage == .touching ? "Tänker" : stage.title, size: 36, centered: false, dots: true, wait: stage.pause)
                if case .searching(let what) = stage, !what.isEmpty { Text(what).font(.ink(.note)).foregroundStyle(Look.muted).lineLimit(2) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
