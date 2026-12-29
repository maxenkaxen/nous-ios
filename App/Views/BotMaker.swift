import SwiftUI

/// Skapa en bot: beskriv jobbet, se förslaget, ändra om det behövs och sätt i gång.
struct BotMaker: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @FocusState private var writing: Bool
    @State private var text = ""
    @State private var wish = ""
    @State private var draft: BotDraft?
    @State private var busy = false
    @State private var changing = false
    @State private var trouble: String?
    @State private var work: Task<Void, Never>?

    private static let ideas = ["Ett kort morgonbrev med vädret och tre nyheter på vardagar", "Hitta billiga helgresor och säg till när något dyker upp", "Förhör mig på glosor varje eftermiddag"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundButton(label: "Stäng", icon: .close, kind: .ring) { model.making = false }
                Text("Ny bot").font(.ink(.title)).foregroundStyle(Look.text).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !wish.isEmpty { Bubble(message: Message(id: "beskrivning", role: .du, text: wish, at: .distantPast)) }
                    if busy { thinking } else if let draft { proposal(draft) } else { start }
                    if let trouble { Label { Text(trouble) } icon: { Icon(.warning, size: 20) }.font(.ink(.note)).foregroundStyle(Look.warning) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            if !busy { if draft == nil || changing { field } else { buttons } }
        }
        .background { Look.back.ignoresSafeArea() }
        .animation(.smooth(duration: 0.35), value: busy)
        .animation(.smooth(duration: 0.35), value: changing)
        .onAppear {
            if Demo.page == .skapa { wish = "Ge mig tre enkla middagar i veckan och skriv inköpslistan"; draft = Demo.draft } else if Demo.page == nil { writing = true }
        }
        .onDisappear { work?.cancel() }
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 14) {
            Written("Vad ska den göra?", size: 44, centered: false).accessibilityAddTraits(.isHeader)
            Text("Beskriv jobbet som för en vän. Säg gärna när det ska göras.").foregroundStyle(Look.muted)
            ForEach(Self.ideas, id: \.self) { idea in
                Button { text = idea; writing = true } label: {
                    Text(idea)
                        .font(.ink(.note))
                        .foregroundStyle(Look.text)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .pen(20, start: 0.4, weight: 1.6, seed: Double(idea.count % 7))
                        .contentShape(.rect)
                }
                .buttonStyle(Press())
            }
        }
    }

    private var thinking: some View {
        HStack(spacing: 16) {
            AnimalView(animal: draft?.animal ?? .uggla, mood: .working, size: 84, weight: 2, drawn: true)
            Written("Funderar", size: 38, centered: false, dots: true)
        }
    }

    private func proposal(_ draft: BotDraft) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                AnimalView(animal: draft.animal, mood: .awake, size: 108, weight: 2.3, drawn: true)
                VStack(alignment: .leading, spacing: 4) {
                    Written("Jag heter \(draft.name).", size: 36, centered: false)
                    Text("\(draft.role). Så här har jag förstått det:").font(.ink(.note)).foregroundStyle(Look.muted)
                }
            }
            VStack(spacing: 0) {
                let rows = Self.rows(draft)
                ForEach(rows, id: \.what) { row in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Icon(row.icon, size: 21).foregroundStyle(Look.accent).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                        Text(row.what).foregroundStyle(Look.muted).frame(width: 72, alignment: .leading)
                        Text(row.text).foregroundStyle(Look.text).frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 12)
                    }
                    .font(.ink(.note))
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                    if row.what != rows.last?.what { PenLine(weight: 1.2).fill(Look.pen.opacity(0.7)).frame(height: 3) }
                }
            }
            .padding(.horizontal, 18)
            .pen(20, start: 0.02, weight: 1.9, seed: 2)
            AnimalPicker(chosen: draft.figure) { self.draft?.figure = $0.rawValue }
        }
    }

    private struct Row { let icon: Sign, what: String, text: String }

    private static func rows(_ draft: BotDraft) -> [Row] {
        var out = [Row(icon: .clock, what: "När", text: draft.when.isEmpty ? "När du skriver till mig" : draft.when), Row(icon: .file, what: "Gör", text: draft.job)]
        if let text = draft.remembers, !text.isEmpty { out.append(Row(icon: .memory, what: "Minns", text: text)) }
        if let drive = draft.drive, drive > 0 { out.append(Row(icon: .dream, what: "Själv", text: drive == 1 ? "Hör av sig när något är värt det" : "Hör gärna av sig, även utan att du frågar")) }
        if let text = draft.asks, !text.isEmpty { out.append(Row(icon: .copied, what: "Frågar", text: text)) }
        return out
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("", text: $text, prompt: Text(draft == nil ? "Beskriv jobbet" : "Vad ska jag ändra?").foregroundStyle(Look.muted), axis: .vertical)
                .lineLimit(1...5)
                .focused($writing)
                .foregroundStyle(Look.text)
                .tint(Look.accent)
                .padding(.vertical, 8)
                .accessibilityLabel(draft == nil ? "Beskriv jobbet" : "Vad ska ändras?")
            RoundButton(label: "Skicka", icon: .up, kind: .main) { ask() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.leading, 20)
        .padding(8)
        .pen(30, fill: Look.card, start: 0.55, weight: 2.3, seed: 1)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var buttons: some View {
        HStack(spacing: 14) {
            Button { changing = true; writing = true } label: {
                Text("Ändra").font(.ink(.title)).foregroundStyle(Look.text).frame(width: 120).frame(minHeight: 58).pen(29, start: 0.55, weight: 1.9, seed: 3).contentShape(.capsule)
            }
            .buttonStyle(Press())
            MainButton(title: "Sätt i gång") { create() }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private func ask() {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, !busy else { return }
        (wish, trouble, busy, writing) = (words, nil, true, false)
        work = Task {
            let answer = await store.suggest(words, earlier: draft)
            guard !Task.isCancelled else { return }
            busy = false
            switch answer {
            case .success(let new): (draft, text, changing) = (new, "", false)
            case .failure(let why): trouble = why.text
            }
        }
    }

    private func create() {
        guard let draft, !busy else { return }
        (trouble, busy) = (nil, true)
        work = Task {
            let why = await store.create(draft)
            busy = false
            if let why { trouble = why.text } else { model.making = false }
        }
    }
}

/// Välj djur.
struct AnimalPicker: View {
    let chosen: String
    let choose: (Animal) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Animal.allCases, id: \.self) { animal in
                    let on = animal.rawValue == chosen
                    Button { choose(animal) } label: {
                        ZStack {
                            if on { PenRing(radius: 32, start: 0.1, weight: 2.2, seed: 2).fill(Look.accent) }
                            AnimalView(animal: animal, mood: on ? .awake : .asleep, size: 46, weight: 1.5)
                        }
                        .frame(width: 64, height: 64)
                        .opacity(on ? 1 : 0.6)
                        .contentShape(.circle)
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel(animal.name)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(6)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: chosen)
    }
}
