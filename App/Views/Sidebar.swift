import SwiftUI

/// Sidan med chattlistan bakom. Sidan skjuts åt höger när listan öppnas.
struct Drawer<Page: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @ViewBuilder let page: Page
    /// Nollas av sig själv, även om systemet avbryter dragningen.
    @GestureState(resetTransaction: Transaction(animation: .smooth(duration: 0.28))) private var pull = 0.0

    var body: some View {
        GeometryReader { proxy in
            let width = min(Double(proxy.size.width) * 0.85, 360), at = Ease.clamp((model.drawer ? width : 0) + pull, 0, width), part = at / width
            ZStack(alignment: .leading) {
                Look.menu.ignoresSafeArea()
                // Finns bara när den syns, annars hittar VoiceOver knapparna i den.
                if part > 0 || model.drawer {
                    Sidebar()
                        .frame(width: width)
                        .opacity(part)
                        .allowsHitTesting(model.drawer)
                }
                page
                    .frame(width: proxy.size.width)
                    .background { Look.back.ignoresSafeArea() }
                    .overlay {
                        if part > 0 {
                            Look.menu.opacity(0.55 * part)
                                .ignoresSafeArea()
                                .onTapGesture { model.drawer = false }
                                .accessibilityLabel("Stäng listan")
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                    .offset(x: at)
                    .accessibilityHidden(model.drawer)
            }
            .simultaneousGesture(drag(width), isEnabled: model.page == .chat)
        }
        .animation(.smooth(duration: 0.32), value: model.drawer)
        .onChange(of: model.drawer) { _, open in
            if open { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        }
    }

    /// Dra från vänsterkanten för att öppna, och var som helst för att stänga. Hos en bot går man tillbaka i stället.
    private func drag(_ width: Double) -> some Gesture {
        DragGesture(minimumDistance: 20)
            .updating($pull) { drag, pull, _ in if counts(drag) { pull = Double(drag.translation.width) } }
            .onEnded { drag in
                guard counts(drag) else { return }
                model.drawer = (model.drawer ? width : 0) + Double(drag.predictedEndTranslation.width) > width / 2
            }
    }

    private func counts(_ drag: DragGesture.Value) -> Bool {
        (model.drawer || (drag.startLocation.x < 32 && store.spot != .bot)) && abs(drag.translation.width) > abs(drag.translation.height)
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @State private var query = ""
    @State private var renaming: Chat?
    @State private var removing: Chat?
    @State private var name = ""
    /// Sektionen som listan visar. Följer chatten på skärmen varje gång listan öppnas.
    @State private var section = Mode.chat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Mark()
                Written("Nous", size: 42, centered: false).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            Tabs(at: section == .bot ? 1 : 0) { new in withAnimation(.smooth(duration: 0.25)) { section = new } }.padding(.bottom, 12)
            HStack(spacing: 10) {
                Icon(.search, size: 19).foregroundStyle(Look.text)
                TextField("", text: $query, prompt: Text("Sök").foregroundStyle(Look.muted)).foregroundStyle(Look.text).tint(Look.accent).submitLabel(.search).accessibilityLabel("Sök bland chattar")
                if !query.isEmpty { Button { query = "" } label: { Icon(.close, size: 15).foregroundStyle(Look.text).frame(width: 32, height: 44) }.accessibilityLabel("Rensa") }
            }
            .padding(.leading, 18)
            .padding(.trailing, 10)
            .frame(minHeight: 48)
            .pen(24, fill: Look.card, start: 0.55, weight: 1.8, seed: 2)
            .padding(.bottom, 10)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if query.isEmpty {
                        if section == .bot {
                            action("Skapa en bot", .plus) { model.making = true }
                            ForEach(store.bots) { botRow($0) }
                        } else {
                            action("Ny chatt", .new) { store.startNew() }
                            ForEach(ChatGroup.group(store.chats)) { group in
                                Text(group.name).font(.ink(.label)).foregroundStyle(Look.muted).padding(.leading, 18).padding(.top, 20).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
                                ForEach(group.chats) { row($0) }
                            }
                        }
                    } else {
                        let found = store.found(query)
                        if found.isEmpty { Text("Inget hittades").foregroundStyle(Look.muted).padding(18) }
                        ForEach(found) { row($0) }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            BrainMenu()
        }
        .padding(.horizontal, 16)
        .task(id: query) { await store.search(query) }
        .onAppear { section = store.mode }
        .alert("Byt namn", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }), presenting: renaming) { chat in
            TextField("Namn", text: $name)
            Button("Spara") { Task { await store.rename(chat.id, name) } }
            Button("Avbryt", role: .cancel) {}
        }
        .confirmationDialog("Ta bort chatten?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible, presenting: removing) { chat in
            Button("Ta bort \(chat.title)", role: .destructive) { Task { await store.delete(chat.id) } }
            Button("Avbryt", role: .cancel) {}
        }
    }

    private func action(_ title: String, _ icon: Sign, _ run: @escaping () -> Void) -> some View {
        Button { run(); model.drawer = false } label: {
            HStack(spacing: 14) {
                Icon(icon).frame(width: 24)
                Text(title).fontWeight(.medium)
            }
            .foregroundStyle(Look.accent)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
    }

    private func botRow(_ bot: Bot) -> some View {
        Button {
            model.drawer = false
            Task { await store.open(bot.id) }
        } label: {
            HStack(spacing: 12) {
                AnimalView(animal: bot.animal, mood: bot.mood(), size: 40, weight: 1.3)
                VStack(alignment: .leading, spacing: 0) {
                    Text(bot.name).foregroundStyle(Look.text).lineLimit(1)
                    Text(bot.role).font(.ink(.tiny)).foregroundStyle(Look.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(bot.word.text).font(.ink(.tiny)).foregroundStyle(bot.word.color)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background { if bot.id == store.current { Color.clear.pen(20, fill: Look.card, start: 0.4, weight: 1.5, seed: 5) } }
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .combine)
    }

    private func row(_ chat: Chat) -> some View {
        Button {
            model.drawer = false
            Task { await store.open(chat.id) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(chat.title).foregroundStyle(Look.text).lineLimit(1)
                    if !query.isEmpty, let hit = store.hits.first(where: { $0.id == chat.id }) { Text(hit.snippet).font(.ink(.tiny)).foregroundStyle(Look.muted).lineLimit(1) }
                }
                Spacer(minLength: 0)
                if store.turns[chat.id] != nil { ProgressView().controlSize(.small).tint(Look.accent) }
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .background { if chat.id == store.current { Color.clear.pen(20, fill: Look.card, start: 0.4, weight: 1.5, seed: 5) } }
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(chat.id == store.current ? .isSelected : [])
        .contextMenu {
            Button("Byt namn", systemImage: "pencil") { name = chat.title; renaming = chat }
            Button("Ta bort", systemImage: "trash", role: .destructive) { removing = chat }
        }
    }
}

/// Vem som svarar, och uppgifter om appen.
private struct BrainMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @State private var leaving = false

    var body: some View {
        Menu {
            Picker("Vem svarar?", selection: Binding(get: { store.chosen?.id ?? "" }, set: { id in Task { await store.choose(id) } })) {
                ForEach(store.brains) { brain in Text(brain.ready ? "\(brain.name), \(brain.place.lowercased())" : "\(brain.name), svarar inte nu").tag(brain.id) }
            }
            Text(Signing.text.map { "Bygge \(Signing.build), öppnas till \($0)" } ?? "Bygge \(Signing.build)")
            Button("Koppla bort servern", systemImage: "link.badge.minus", role: .destructive) { leaving = true }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.chosen?.name ?? "Nous").fontWeight(.medium).foregroundStyle(Look.text)
                    Text(store.link == .lost ? "Ingen kontakt" : store.chosen?.place ?? "Inte ansluten").font(.ink(.label)).foregroundStyle(store.link == .lost ? Look.warning : Look.muted)
                }
                Spacer()
                Icon(.choose, size: 18).foregroundStyle(Look.text)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 60)
            .contentShape(.rect)
        }
        .confirmationDialog("Koppla bort servern?", isPresented: $leaving, titleVisibility: .visible) {
            Button("Koppla bort", role: .destructive) { model.disconnect() }
            Button("Avbryt", role: .cancel) {}
        } message: { Text("Chattarna försvinner från telefonen men finns kvar på servern.") }
    }
}
