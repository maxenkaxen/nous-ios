import SwiftUI

/// Alla bottar. Den som jobbar ligger överst och större.
struct BotsPage: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            Tabs(chosen: store.mode) { store.startNew($0) }.padding(.horizontal, 24).padding(.top, 8)
            if store.bots.isEmpty { empty } else { list }
            MainButton(title: "Skapa en bot") { model.making = true }.padding(.horizontal, 24).padding(.vertical, 10)
        }
        .task {
            // Håller listan färsk medan den syns.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(store.bots.contains { $0.state == .working } ? 4 : 15))
                if !Task.isCancelled, store.visible { await store.refresh() }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            HStack(spacing: 18) {
                AnimalView(animal: .rav, size: 84, weight: 1.9, drawn: true)
                AnimalView(animal: .uggla, size: 118, weight: 2.3, drawn: true)
                AnimalView(animal: .hare, size: 84, weight: 1.9, drawn: true)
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
        let busy = store.bots.first { $0.state == .working }, rest = store.bots.filter { $0.id != busy?.id }
        return ScrollView {
            VStack(spacing: 12) {
                if let busy { big(busy) }
                VStack(spacing: 0) {
                    ForEach(rest) { bot in
                        row(bot)
                        if bot.id != rest.last?.id { PenLine(weight: 1.2).fill(Look.pen.opacity(0.7)).frame(height: 3) }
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

    private func big(_ bot: Bot) -> some View {
        Button { open(bot) } label: {
            HStack(spacing: 18) {
                RingedAnimal(animal: bot.animal, mood: .working, size: 116)
                VStack(alignment: .leading, spacing: 2) {
                    Text(bot.name).font(.ink(.title)).foregroundStyle(Look.text)
                    Text(bot.role).font(.ink(.small)).foregroundStyle(Look.muted)
                    Text(bot.news()).font(.ink(.label)).foregroundStyle(Look.text).lineLimit(3).padding(.top, 4)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .pen(26, fill: Look.card, start: 0.55, weight: 2, seed: 3)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .combine)
    }

    private func row(_ bot: Bot) -> some View {
        Button { open(bot) } label: {
            HStack(spacing: 14) {
                AnimalView(animal: bot.animal, mood: bot.mood, size: 58)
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
            .frame(minHeight: 84)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .combine)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func open(_ bot: Bot) { Task { await store.open(bot.id) } }
}

/// Överst i en bots chatt: boten själv, och när den vaknar nästa gång.
struct BotTop: View {
    @Environment(Store.self) private var store
    let bot: Bot

    var body: some View {
        VStack(spacing: 4) {
            AnimalView(animal: bot.animal, mood: store.turn != nil ? .working : bot.state == .asking ? .asking : .awake, size: 124, weight: 2.5, drawn: true)
            Text(bot.on && bot.next != nil ? "Vaknar " + Routine.soon(bot.next ?? .now, now: .now, calendar: .current) : bot.when.isEmpty ? "Svarar när du skriver" : "Rutinen är avstängd")
                .font(.ink(.small))
                .foregroundStyle(Look.muted)
            if store.shown.isEmpty, store.turn == nil {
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
        .padding(.bottom, 4)
    }
}

/// Raderna under ett svar: vad boten minns nu, en ny rutin eller hur mycket hjälparna läste.
struct NoteRow: View {
    let note: Note

    var body: some View {
        switch note.sort {
        case "rutin":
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
        case "hjälpare": line(.lantern, note.text)
        case "glömde": line(.memory, "Glömde en sak som inte stämmer längre")
        default: line(.memory, "Minns: " + note.text)
        }
    }

    private func line(_ icon: Sign, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Icon(icon, size: 18).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
            Text(text)
        }
        .font(.ink(.small))
        .foregroundStyle(Look.muted)
        .accessibilityElement(children: .combine)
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
