import SwiftUI

/// Allt om en bot: jobbet, tiderna, vad den har planerat, vad den minns och vad den drömde.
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
                part("Egna initiativ") { drive(draft) }
                if !detail.plans.isEmpty { part("Inplanerat") { plans(detail) } }
                part("Jobb") {
                    TextField("Jobb", text: Binding(get: { self.draft?.job ?? "" }, set: { self.draft?.job = String($0.prefix(4000)) }), axis: .vertical).lineLimit(3...12).foregroundStyle(Look.text).tint(Look.accent).padding(.horizontal, 18).padding(.vertical, 12).pen(20, fill: Look.card, start: 0.5, weight: 1.7, seed: 4)
                }
                part("Minns \(detail.memory.count) \(detail.memory.count == 1 ? "sak" : "saker") om dig") { memory(detail) }
                part("Drömmar") { dream(detail.bot) }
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
                Text(draft.when).foregroundStyle(Look.text)
                times(draft.times ?? [])
                if detail.draft.days != nil {
                    Toggle("Vaknar av sig själv", isOn: Binding(get: { self.detail?.bot.on ?? false }, set: { turn($0) })).foregroundStyle(Look.text).tint(Look.bubble)
                }
            } else {
                Text("Ingen rutin. Välj dagar om boten ska jobba av sig själv.").font(.ink(.small)).foregroundStyle(Look.muted)
            }
        }
    }

    private func times(_ times: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(times.indices, id: \.self) { n in
                HStack(spacing: 14) {
                    Icon(.clock, size: 22).foregroundStyle(Look.accent)
                    DatePicker("Klockslag \(n + 1)", selection: clock(n), displayedComponents: .hourAndMinute).labelsHidden().tint(Look.accent)
                    Spacer()
                    if times.count > 1 { RoundButton(label: "Ta bort klockan \(times[n])", icon: .close) { draft?.times?.remove(at: n) } }
                }
                .frame(minHeight: 44)
            }
            if let more = Routine.another(times) {
                Button { draft?.times?.append(more) } label: {
                    HStack(spacing: 14) { Icon(.plus, size: 20).frame(width: 22); Text("Lägg till en tid") }.foregroundStyle(Look.accent).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Press())
            }
        }
        .animation(.smooth(duration: 0.25), value: times.count)
    }

    /// Hur gärna den hör av sig utan att någon har bett om det.
    private func drive(_ draft: BotDraft) -> some View {
        let chosen = draft.drive ?? 1
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(Array(["Aldrig", "Lagom", "Ofta"].enumerated()), id: \.offset) { n, title in
                    let on = n == chosen
                    Button { self.draft?.drive = n } label: {
                        Text(title)
                            .font(.ink(.title))
                            .foregroundStyle(on ? Look.back : Look.text)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background { Color.clear.pen(21, fill: on ? Look.accent : nil, start: 0.45, weight: 1.6, seed: Double(n + 2)).padding(1) }
                            .contentShape(.rect)
                    }
                    .buttonStyle(Press())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .sensoryFeedback(.selection, trigger: chosen)
            Text(["Hör bara av sig på sina tider och när du har bett om det.", "Hör av sig när något är värt det, högst en gång om dagen mellan 8 och 21.", "Hör gärna av sig, högst tre gånger om dagen mellan 8 och 21."][min(2, max(0, chosen))])
                .font(.ink(.small)).foregroundStyle(Look.muted)
        }
    }

    private func plans(_ detail: BotDetail) -> some View {
        VStack(spacing: 0) {
            ForEach(detail.plans) { plan in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(plan.text).font(.ink(.note)).foregroundStyle(Look.text)
                        Text((plan.asked ? "Påminner " : "Hör av sig ") + Routine.soon(plan.at, now: .now, calendar: .current)).font(.ink(.small)).foregroundStyle(Look.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    RoundButton(label: "Ta bort: " + plan.text, icon: .close) { cancel(plan) }
                }
                .padding(.vertical, 6)
                if plan.id != detail.plans.last?.id { PenLine(weight: 1.2).fill(Look.pen.opacity(0.7)).frame(height: 3) }
            }
        }
    }

    private func dream(_ bot: Bot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let dream = bot.dream {
                Text(dream.text).foregroundStyle(Look.text)
                Text(Self.result(dream)).font(.ink(.small)).foregroundStyle(Look.muted)
            } else {
                Text("När det är lugnt somnar den, går igenom sina minnen och förbereder sig.").font(.ink(.small)).foregroundStyle(Look.muted)
            }
            Button { Task { if await store.adjust({ try await $0.dream(id) }) { model.looking = nil } } } label: {
                HStack(spacing: 12) { Icon(.dream, size: 24); Text("Låt den drömma nu") }.foregroundStyle(Look.accent).frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(Press())
        }
    }

    /// Vad drömmen gjorde med minnena.
    private static func result(_ dream: Dream) -> String {
        let when = Chat(id: "", title: "", mode: .bot, updated: dream.at).when()
        let parts = [dream.kept > 0 ? "sparade \(dream.kept)" : nil, dream.dropped > 0 ? "städade bort \(dream.dropped)" : nil].compactMap { $0 }
        return when + (parts.isEmpty ? ", minnena fick vara som de var" : ", " + parts.joined(separator: " och ") + (dream.kept + dream.dropped == 1 ? " minne" : " minnen"))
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

    private func clock(_ n: Int) -> Binding<Date> {
        Binding {
            // Raden kan vara på väg bort.
            let times = draft?.times ?? [], time = Routine.clock(times.indices.contains(n) ? times[n] : nil) ?? (8, 0)
            return Calendar.current.date(bySettingHour: time.0, minute: time.1, second: 0, of: .now) ?? .now
        } set: { date in
            let part = Calendar.current.dateComponents([.hour, .minute], from: date)
            if draft?.times?.indices.contains(n) == true { draft?.times?[n] = Routine.time(part.hour ?? 8, part.minute ?? 0) }
        }
    }

    private func toggle(_ day: Int) {
        var days = Set(draft?.days ?? [])
        if !days.insert(day).inserted { days.remove(day) }
        draft?.days = days.isEmpty ? nil : days.sorted()
        draft?.times = days.isEmpty ? nil : draft?.times ?? ["08.00"]
    }

    private func turn(_ on: Bool) {
        detail?.bot.on = on
        Task { if !(await store.adjust { try await $0.turn(id, on: on) }) { detail?.bot.on = !on } }
    }

    private func forget(_ memory: Memory) {
        Task { if await store.adjust({ try await $0.forget(memory.id) }) { withAnimation(.smooth) { detail?.memory.removeAll { $0.id == memory.id } } } }
    }

    private func cancel(_ plan: Plan) {
        Task { if await store.adjust({ try await $0.cancel(plan.id) }) { withAnimation(.smooth) { detail?.plans.removeAll { $0.id == plan.id } } } }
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
