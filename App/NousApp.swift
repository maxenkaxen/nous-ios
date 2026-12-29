import SwiftUI

@main
struct NousApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                // En ny modell i rundturen ska börja om från början.
                .id(ObjectIdentifier(model))
                .environment(model)
                .environment(model.store)
                .environment(\.stillArt, Demo.still)
                .house()
                .task { Demo.note() }
                .task { await Demo.tour { model = AppModel() } }
                .onOpenURL { model.open($0) }
        }
    }
}

extension View {
    /// Det som gäller överallt. Behövs också på sidor som läggs ovanpå.
    func house() -> some View {
        preferredColorScheme(.dark)
            .font(.ink(.body))
            .textRenderer(Roomy())
            // Appen är på svenska även om telefonen är på engelska.
            .environment(\.locale, Locale(identifier: "sv_SE"))
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var model = model
        Drawer {
            ZStack {
                switch model.page {
                case .welcome: WelcomePage()
                case .pair: PairPage()
                case .chat: ChatPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.smooth(duration: 0.45), value: model.page)
            // Ligger utanför sidorna, så att snäckan kan formas om till händerna.
            .artBehind()
        }
        .fullScreenCover(isPresented: $model.making) { BotMaker().house() }
        .fullScreenCover(item: $model.looking) { BotSheet(id: $0).house() }
        .onChange(of: phase, initial: true) { _, new in if new != .inactive { model.visible(new == .active) } }
        .task(id: phase) {
            guard phase == .active, model.page == .chat else { return }
            await store.refresh()
        }
        .task(id: store.offline) {
            // Kopplar upp sig själv igen när nätet kommer tillbaka.
            while store.offline, Demo.page == nil, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if phase == .active { await store.refresh() }
            }
        }
        .onChange(of: store.unpaired) { _, gone in
            if gone { model.pairAgain() }
        }
    }
}
