import SwiftUI

/// Samtalet. Följer med nedåt när svaret växer, men bara om man redan är längst ner.
struct Transcript: View {
    @Environment(Store.self) private var store
    @State private var atEnd = true

    private struct Place: Equatable { let height: CGFloat, atEnd: Bool }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(store.shown) { message in
                        if message.role == .du { Bubble(message: message) } else { Reply(message: message, last: message.id == store.shown.last?.id && store.turn == nil) }
                    }
                    if let turn = store.turn {
                        // Söker den mitt i svaret ska det som redan står där vara kvar.
                        if !turn.text.isEmpty { AnswerView(text: turn.text).padding(.horizontal, 4) }
                        if turn.stage != .answering { Pending(stage: turn.stage) }
                    } else if store.lost[store.current] != nil {
                        Fault(text: "Frågan kom inte fram.")
                    }
                    Color.clear.frame(height: 1).id("slut")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .scrollDismissesKeyboard(.interactively)
            .onScrollGeometryChange(for: Place.self) { Place(height: $0.containerSize.height, atEnd: $0.contentOffset.y + $0.containerSize.height > $0.contentSize.height - 80) } action: { old, new in
                // Kommer tangentbordet upp när man är längst ner ska slutet fortfarande synas.
                if old.height != new.height, old.atEnd { reader.scrollTo("slut", anchor: .bottom) } else { atEnd = new.atEnd }
            }
            .onChange(of: store.shown.count) { if atEnd { reader.scrollTo("slut", anchor: .bottom) } }
            .onChange(of: store.turn?.text) { if atEnd { reader.scrollTo("slut", anchor: .bottom) } }
            .onChange(of: store.turn?.ask.id) { _, new in
                // En ny fråga: ner till den, så att både den och det förra svaret syns.
                if new != nil { withAnimation(.smooth) { reader.scrollTo("slut", anchor: .bottom) } }
            }
            .overlay(alignment: .bottom) {
                if !atEnd {
                    RoundButton(label: "Till slutet", icon: .down, kind: .solid) { withAnimation(.smooth) { reader.scrollTo("slut", anchor: .bottom) } }
                        .padding(.bottom, 10)
                        .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.2), value: atEnd)
        }
        .id(store.current)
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
        VStack(alignment: .leading, spacing: 8) {
            Text(message.text)
            if let files = message.files, !files.isEmpty {
                Label(files.joined(separator: ", "), systemImage: "doc.text").font(.footnote).lineLimit(2)
            }
        }
        .lineSpacing(4)
        .foregroundStyle(Look.bubbleText)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .pen(24, fill: Look.bubble, start: 0.4, weight: 2.5, seed: Double(message.text.count % 7), show: drawn)
        .textSelection(.enabled)
        .padding(.leading, 52)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityLabel("Du skrev: " + message.text)
        .onAppear { if drawn < 1 { withAnimation(calm ? nil : .easeOut(duration: 0.8)) { drawn = 1 } } }
    }
}

private struct Reply: View {
    @Environment(Store.self) private var store
    let message: Message
    let last: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !message.text.isEmpty { AnswerView(text: message.text) }
            if let sources = message.sources, !sources.isEmpty { Sources(sources: sources) }
            if let fault = message.fault { Fault(text: fault, retry: last) }
            if message.stopped == true { Text("Du stoppade svaret.").font(.callout).foregroundStyle(Look.muted) }
            if !message.text.isEmpty {
                HStack(spacing: 0) {
                    CopyButton(label: "Kopiera svaret", text: message.text)
                    if last, message.fault == nil { RoundButton(label: "Gör om", icon: .redo) { store.redo() } }
                    Spacer()
                    if let brain = message.brain { Text(brain).font(.caption).foregroundStyle(Look.muted) }
                }
                .padding(.leading, -13)
            } else if message.stopped == true, last {
                RoundButton(label: "Gör om", icon: .redo) { store.redo() }.padding(.leading, -13)
            }
        }
        .padding(.horizontal, 4)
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
                                Text(url.host() ?? "").font(.caption).foregroundStyle(Look.muted)
                            }
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                    }
                }
            }
        } label: {
            Text(sources.count == 1 ? "1 källa" : "\(sources.count) källor").foregroundStyle(Look.muted).frame(minHeight: 36)
        }
        .font(.callout)
        .tint(Look.muted)
    }
}

private struct Fault: View {
    @Environment(Store.self) private var store
    let text: String
    var retry = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(text, systemImage: "exclamationmark.circle").foregroundStyle(Look.warning)
            if retry {
                Button("Försök igen") { store.redo() }.fontWeight(.medium).foregroundStyle(Look.accent).frame(minHeight: 44)
            }
        }
        .font(.callout)
        .padding(.horizontal, 4)
    }
}

/// Vid följdfrågor: en liten rörlig teckning i flödet, så att det förra svaret går att läsa under tiden.
private struct Pending: View {
    let stage: Turn.Stage

    private var motif: Motif { if case .searching = stage { .lant } else { .think } }

    var body: some View {
        HStack(spacing: 14) {
            GeometryReader { proxy in
                let drawing = Gallery.shared.drawings[motif], ratio = (drawing?.width ?? 1) / (drawing?.height ?? 1)
                let width = Double(proxy.size.width), height = Double(proxy.size.height)
                ArtView(cue: Cue(motif: motif, frame: Frame(x: width / 2, y: height / 2, width: min(width, (height - 8) * ratio))), thickness: 1.05)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(stage == .touching ? "Tänker" : stage.title).font(.body.weight(.medium)).foregroundStyle(Look.text)
                if case .searching(let what) = stage, !what.isEmpty { Text(what).font(.callout).foregroundStyle(Look.muted).lineLimit(2) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
