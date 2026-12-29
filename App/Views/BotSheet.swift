import SwiftUI

/// Allt om en bot: jobbet, rutinen och vad den minns.
struct BotSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    let id: String
    @State private var detail: BotDetail?
    @State private var draft: BotDraft?
    @State private var saving = false
    @State private var removing = false

    private var changed: Bool { draft != detail?.draft }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundButton(label: "Stäng", icon: .close, kind: .ring) { model.looking = nil }
                Text(detail?.bot.name ?? "").font(.ink(.title)).foregroundStyle(Look.text).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                RoundButton(label: "Kör nu", icon: .play, kind: .ring) {
                    Task { if await store.adjust({ try await $0.run(id) }) { model.looking = nil } }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            if let detail, let draft { content(detail, draft) } else { Spacer(); ProgressView().tint(Look.accent); Spacer() }
            if let notice = store.notice { Text(notice).font(.ink(.note)).foregroundStyle(Look.warning).padding(.horizontal, 24) }
            if changed, detail != nil {
                MainButton(title: saving ? "Sparar" : "Spara") { save() }.disabled(saving || draft?.job.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false || draft?.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false).padding(.horizontal, 24).padding(.vertical, 10)
            }
        }
        .background { Look.back.ignoresSafeArea() }
        .animation(.smooth(duration: 0.3), value: changed)
        .task { await load() }
        .confirmationDialog("Ta bort boten?", isPresented: $removing, titleVisibility: .visible) {
            Button("Ta bort \(detail?.bot.name ?? "")", role: .destructive) { Task { if await store.deleteBot(id) { model.looking = nil } } }
            Button("Avbryt", role: .cancel) {}
        } message: { Text("Chatten och allt den minns försvinner också.") }
    }

    private func content(_ detail: BotDetail, _ draft: BotDraft) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                AnimalPicker(chosen: draft.figure) { self.draft?.figure = $0.rawValue }
                part("Namn") {
                    TextField("Namn", text: Binding(get: { self.draft?.name ?? "" }, set: { self.draft?.name = String($0.prefix(20)) })).foregroundStyle(Look.text).tint(Look.accent).padding(.horizontal, 18).frame(minHeight: 50).pen(20, fill: Look.card, start: 0.5, weight: 1.7, seed: 2)
                }
                part("Rutin") { routine(detail, draft) }
                part("Jobb") {
                    TextField("Jobb", text: Binding(get: { self.draft?.job ?? "" }, set: { self.draft?.job = String($0.prefix(4000)) }), axis: .vertical).lineLimit(3...12).foregroundStyle(Look.text).tint(Look.accent).padding(.horizontal, 18).padding(.vertical, 12).pen(20, fill: Look.card, start: 0.5, weight: 1.7, seed: 4)
                }
                part("Minns \(detail.memory.count) \(detail.memory.count == 1 ? "sak" : "saker") om dig") { memory(detail) }
                Button { removing = true } label: {
                    HStack(spacing: 10) { Icon(.trash, size: 20); Text("Ta bort boten") }.foregroundStyle(Look.warning).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Press())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    private func part(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.ink(.label)).foregroundStyle(Look.muted).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func routine(_ detail: BotDetail, _ draft: BotDraft) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { day in
                    let on = draft.days?.contains(day) == true
                    Button { toggle(day) } label: {
                        Text(Routine.letters[day - 1])
                            .font(.ink(.title))
                            .foregroundStyle(on ? Look.back : Look.text)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background { Color.clear.pen(20, fill: on ? Look.accent : nil, start: 0.3, weight: 1.5, seed: Double(day)).padding(1) }
                            .contentShape(.rect)
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel(Routine.names[day - 1])
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            if draft.days?.isEmpty == false {
                HStack {
                    Text(draft.when).foregroundStyle(Look.text)
                    Spacer()
                    DatePicker("Klockslag", selection: clock, displayedComponents: .hourAndMinute).labelsHidden().tint(Look.accent)
                }
                if detail.draft.days != nil {
                    Toggle("Vaknar av sig själv", isOn: Binding(get: { self.detail?.bot.on ?? false }, set: { turn($0) })).foregroundStyle(Look.text).tint(Look.bubble)
                }
            } else {
                Text("Ingen rutin. Välj dagar om boten ska jobba av sig själv.").font(.ink(.small)).foregroundStyle(Look.muted)
            }
        }
    }

    @ViewBuilder private func memory(_ detail: BotDetail) -> some View {
        if detail.memory.isEmpty {
            Text("Inget än. Berätta något för den, så kommer det hit.").font(.ink(.small)).foregroundStyle(Look.muted)
        } else {
            VStack(spacing: 0) {
                ForEach(detail.memory) { memory in
                    HStack(spacing: 8) {
                        Text(memory.text).font(.ink(.note)).foregroundStyle(Look.text).frame(maxWidth: .infinity, alignment: .leading)
                        RoundButton(label: "Glöm: " + memory.text, icon: .close) { forget(memory) }
                    }
                    .padding(.vertical, 6)
                    if memory.id != detail.memory.last?.id { PenLine(weight: 1.2).fill(Look.pen.opacity(0.7)).frame(height: 3) }
                }
            }
        }
    }

    private var clock: Binding<Date> {
        Binding {
            let time = Routine.clock(draft?.time) ?? (8, 0)
            return Calendar.current.date(bySettingHour: time.0, minute: time.1, second: 0, of: .now) ?? .now
        } set: { date in
            let part = Calendar.current.dateComponents([.hour, .minute], from: date)
            draft?.time = Routine.time(part.hour ?? 8, part.minute ?? 0)
        }
    }

    private func toggle(_ day: Int) {
        var days = Set(draft?.days ?? [])
        if !days.insert(day).inserted { days.remove(day) }
        draft?.days = days.isEmpty ? nil : days.sorted()
        draft?.time = days.isEmpty ? nil : draft?.time ?? "08.00"
    }

    private func turn(_ on: Bool) {
        detail?.bot.on = on
        Task { if !(await store.adjust { try await $0.turn(id, on: on) }) { detail?.bot.on = !on } }
    }

    private func forget(_ memory: Memory) {
        Task { if await store.adjust({ try await $0.forget(memory.id) }) { withAnimation(.smooth) { detail?.memory.removeAll { $0.id == memory.id } } } }
    }

    private func load() async {
        store.clearNotice()
        guard let new = await store.detail(id) else { return }
        (detail, draft) = (new, new.draft)
    }

    private func save() {
        guard let draft, !saving else { return }
        saving = true
        Task {
            if await store.adjust({ try await $0.save(id, draft) }) { model.looking = nil }
            saving = false
        }
    }
}
