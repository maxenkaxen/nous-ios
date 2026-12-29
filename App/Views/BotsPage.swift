import SwiftUI

/// Alla bottar. Den som jobbar ligger överst och större. Kommer man från chatten ritas sidan streck för streck.
struct BotsPage: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.stillArt) private var still
    /// Hur mycket av strecken runt rutorna som har ritats.
    @State private var ink: Double
    @State private var drawn: Bool

    init(drawn: Bool) {
        _drawn = State(initialValue: drawn)
        _ink = State(initialValue: drawn ? 0 : 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            TabSpace()
            if store.bots.isEmpty { empty } else { list }
            if let notice = store.notice { NoticeRow(text: notice) }
            MainButton(title: "Skapa en bot", show: ink) { model.making = true }.padding(.horizontal, 24).padding(.vertical, 10)
        }
        .onAppear {
            guard ink < 1 else { return }
            if calm || still { ink = 1 } else { withAnimation(.easeInOut(duration: 1.3)) { ink = 1 } }
        }
        .task {
            // Bottar som kommer till senare ska inte ritas en gång till.
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { drawn = false }
        }
        .task {
            // Håller listan färsk medan den syns.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(store.bots.contains { $0.state == .working || $0.state == .dreaming } ? 4 : 15))
                if !Task.isCancelled, store.visible { await store.refresh() }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            HStack(spacing: 18) {
                AnimalView(animal: .rav, size: 84, weight: 1.9, drawn: true, wait: 0.35)
                AnimalView(animal: .uggla, size: 118, weight: 2.3, drawn: true)
                AnimalView(animal: .hare, size: 84, weight: 1.9, drawn: true, wait: 0.7)
            }
            .padding(.bottom, 16)
            Headline("Skaffa en hjälpreda")
            Text("Ge den ett jobb, så gör den det på egen hand och säger till när den är klar.")
                .foregroundStyle(Look.muted)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
    }

    private var list: some View {
        let busy = store.bots.first { $0.state == .working }, rest = store.bots.filter { $0.id != busy?.id }, first = busy == nil ? 0 : 1
        return ScrollView {
            VStack(spacing: 12) {
                if let busy { big(busy) }
                VStack(spacing: 0) {
                    ForEach(Array(rest.enumerated()), id: \.element.id) { n, bot in
                        row(bot, n + first)
                        if bot.id != rest.last?.id { PenLine(weight: 1.2, show: ink).fill(Look.pen.opacity(0.7)).frame(height: 3) }
                    }
                }
                .padding(.horizontal, 6)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh() }
        .animation(.smooth(duration: 0.3), value: store.bots)
    }

    /// Så länge väntar pennan med en rad.
    private func wait(_ n: Int) -> Double { min(1, Double(n) * 0.16) }

    /// Orden tonar in medan djuret bredvid ritas.
    private func words(_ n: Int, @ViewBuilder _ content: () -> some View) -> some View {
        content().opacity(ink > 0 ? 1 : 0).animation(.easeOut(duration: 0.5).delay(wait(n) + 0.25), value: ink > 0)
    }

    private func big(_ bot: Bot) -> some View {
        Button { open(bot) } label: {
            HStack(spacing: 18) {
                RingedAnimal(animal: bot.animal, mood: .working, size: 116, drawn: drawn)
                words(0) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bot.name).font(.ink(.title)).foregroundStyle(Look.text)
                        Text(bot.role).font(.ink(.small)).foregroundStyle(Look.muted)
                        Text(bot.news()).font(.ink(.label)).foregroundStyle(Look.text).lineLimit(3).padding(.top, 4)
                    }
                    .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .pen(26, fill: Look.card, start: 0.55, weight: 2, seed: 3, show: ink)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .combine)
    }

    private func row(_ bot: Bot, _ n: Int) -> some View {
        Button { open(bot) } label: {
            HStack(spacing: 14) {
                BotAnimal(bot: bot, drawn: drawn, wait: wait(n))
                words(n) {
                    HStack(spacing: 4) {
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(bot.name).font(.ink(.title)).foregroundStyle(Look.text)
                                Text(bot.role).font(.ink(.small)).foregroundStyle(Look.muted).lineLimit(1)
                            }
                            Text(bot.news()).font(.ink(.small)).foregroundStyle(bot.state == .asking ? Look.text : Look.muted).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 4)
                        HStack(spacing: 6) {
                            if bot.state == .asking || bot.state == .done { Circle().fill(bot.word.color).frame(width: 8, height: 8) }
                            Text(bot.word.text).font(.ink(.small)).foregroundStyle(bot.word.color)
                        }
                    }
                }
            }
            .frame(minHeight: 84)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .combine)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func open(_ bot: Bot) { model.pager.enter(bot.id, calm: calm) }
}

/// Överst i en bots chatt: boten själv, och när den brukar jobba.
struct BotTop: View {
    @Environment(Store.self) private var store
    let bot: Bot
    var stirred = false

    private var busy: Bool { store.turns[bot.id] != nil }

    var body: some View {
        VStack(spacing: 4) {
            if busy {
                AnimalView(animal: bot.animal, mood: .working, size: 124, weight: 2.5)
            } else {
                BotAnimal(bot: bot, size: 124, weight: 2.5, drawn: true, stirred: stirred)
            }
            Text(bot.when.isEmpty ? "Svarar när du skriver" : bot.on ? bot.when : "Rutinen är avstängd")
                .font(.ink(.small))
                .foregroundStyle(Look.muted)
                .multilineTextAlignment(.center)
            if store.isEmpty(bot.id) {
                Text("Hej, jag är \(bot.name). Skriv till mig, eller be mig börja direkt.")
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
                Button { Task { await store.adjust { try await $0.run(bot.id) } } } label: {
                    HStack(spacing: 10) { Icon(.play, size: 18); Text("Kör nu").font(.ink(.title)) }
                        .foregroundStyle(Look.text)
                        .padding(.horizontal, 26)
                        .frame(minHeight: 48)
                        .pen(24, start: 0.55, weight: 1.9, seed: 3)
                        .contentShape(.capsule)
                }
                .buttonStyle(Press())
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }
}

/// Sist i chatten när boten sover: när den vaknar, och vad den drömde.
struct SleepRow: View {
    let bot: Bot

    private var dreaming: Bool { bot.state == .dreaming }

    private var words: String {
        if dreaming { return "Går igenom sina minnen och förbereder sig. Skriver du så vaknar jag." }
        return bot.next.map { "Vaknar " + Routine.soon($0, now: .now, calendar: .current) + ", eller när du skriver." } ?? "Vaknar när du skriver."
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Snore(dreaming: dreaming, weight: 1.9).frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 4) {
                Written(dreaming ? "Drömmer" : "Sover", size: 36, centered: false, dots: dreaming)
                Text(words).font(.ink(.small)).foregroundStyle(Look.muted)
                if !dreaming, let dream = bot.dream, !dream.text.isEmpty {
                    HStack(alignment: .top, spacing: 10) {
                        Icon(.dream, size: 22).foregroundStyle(Look.line)
                        Text(dream.text).font(.ink(.note)).foregroundStyle(Look.text)
                    }
                    .padding(.top, 8)
                    .accessibilityElement()
                    .accessibilityLabel("Senaste drömmen: " + dream.text)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .transition(.opacity)
    }
}

/// Raderna under ett svar: vad boten minns nu, en ny rutin eller hur mycket hjälparna läste.
struct NoteRow: View {
    let note: Note

    private var icon: Sign {
        switch note.sort {
        case "hjälpare": .lantern
        case "påminner", "återkommer", "avbokat": .clock
        default: .memory
        }
    }

    var body: some View {
        if note.sort == "rutin" {
            HStack(spacing: 12) {
                Icon(.clock, size: 26).foregroundStyle(Look.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.text == "Avstängd" ? "Rutinen är avstängd" : "Ny rutin").font(.ink(.note)).foregroundStyle(Look.text)
                    if note.text != "Avstängd" { Text(note.text).font(.ink(.small)).foregroundStyle(Look.muted) }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .pen(18, start: 0.4, weight: 1.8, seed: 4)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Icon(icon, size: 18).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                Text(note.words)
            }
            .font(.ink(.small))
            .foregroundStyle(Look.muted)
            .accessibilityElement(children: .combine)
        }
    }
}

/// Hjälparna under en Djupdykning, på varsin gren.
struct HelperTree: View {
    let helpers: [Helper]
    let since: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.periodic(from: since, by: 30)) { context in
                Text(Self.summary(helpers.count, context.date.timeIntervalSince(since))).font(.ink(.small)).foregroundStyle(Look.muted)
            }
            ForEach(helpers) { helper in
                HStack(spacing: 12) {
                    RingedAnimal(animal: helper.animal, mood: helper.done ? .awake : .working, done: helper.done, size: 62)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(helper.name).font(.ink(.body)).foregroundStyle(Look.text).lineLimit(1)
                        Text(helper.text).font(.ink(.small)).foregroundStyle(helper.done ? Look.good : Look.muted).lineLimit(1)
                    }
                }
                .padding(.leading, 40)
                .background(alignment: .leading) { Branch().stroke(Look.line.opacity(0.7), style: StrokeStyle(lineWidth: 1.4, lineCap: .round)).frame(width: 34) }
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
            Text("Stäng appen om du vill. Jag säger till.").font(.ink(.small)).foregroundStyle(Look.muted).frame(maxWidth: .infinity)
        }
        .animation(.smooth(duration: 0.4), value: helpers)
    }

    static func summary(_ count: Int, _ seconds: Double) -> String {
        let words = ["", "En", "Två", "Tre", "Fyra", "Fem", "Sex", "Sju", "Åtta"], minutes = Int(seconds / 60)
        return (words.indices.contains(count) ? words[count] : "\(count)") + " hjälpare" + (minutes > 0 ? ", \(minutes) min hittills" : "")
    }

    /// Från hjälparen ovanför och in mot den här.
    private struct Branch: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX + 10, y: rect.minY - 12))
            path.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control1: CGPoint(x: rect.minX + 7, y: rect.midY - 4), control2: CGPoint(x: rect.minX + 12, y: rect.midY + 2))
            path.move(to: CGPoint(x: rect.minX + 9, y: rect.midY - 8))
            path.addLine(to: CGPoint(x: rect.minX + 10, y: rect.maxY))
            return path
        }
    }
}
