import SwiftData
import SwiftUI
import WidgetFactoryCore

@main
struct WidgetFactoryApp: App {
    @State private var model: AppModel
    @State private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let router = AppRouter()
        let model = AppModel()
        model.start(router: router)
        _model = State(initialValue: model)
        _router = State(initialValue: router)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(router)
                // The context comes from the model rather than `.modelContainer` so it can be
                // replaced when a widget has changed the store behind the app's back.
                .modelContext(model.context)
                .onOpenURL { url in
                    guard let link = DeepLink(url: url) else { return }
                    model.open(link, router: router)
                }
                // An intent can post this from any thread.
                .onReceive(
                    NotificationCenter.default.publisher(for: SharedState.navigationRequested)
                        .receive(on: DispatchQueue.main)
                ) { _ in
                    model.consumePendingNavigation(router: router)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    model.dayDidChange()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.sceneDidBecomeActive(router: router)
            }
        }
    }
}
