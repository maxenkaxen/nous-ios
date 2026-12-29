import SwiftUI

@main
struct NousApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(model.store)
                .environment(\.stillArt, Demo.still)
                .preferredColorScheme(.dark)
                .font(.ink(.body))
                .textRenderer(Roomy())
                .task { Demo.note() }
                // Appen är på svenska även om telefonen är på engelska.
                .environment(\.locale, Locale(identifier: "sv_SE"))
                .onOpenURL { model.open($0) }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase

    var body: some View {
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
