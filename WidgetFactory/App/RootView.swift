import SwiftUI
import WidgetFactoryCore

/// The splash screen, then the app. Also owns the alert for failed operations.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var showsSplash = !LaunchOptions.skipsSplash

    var body: some View {
        @Bindable var model = model

        ZStack {
            MainView()

            if showsSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .task {
            guard showsSplash else { return }
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.easeOut(duration: 0.35)) {
                showsSplash = false
            }
        }
        .alert(
            "Something Went Wrong",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

/// The navigation stack and every sheet that can sit on top of it.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.path) {
            HomeView()
                .navigationDestination(for: ListSource.self) { source in
                    TodoListScreen(source: source)
                }
        }
        .sheet(item: $router.sheet) { sheet in
            SheetView(sheet: sheet)
        }
        .onChange(of: router.sheet == nil) { _, isClosed in
            // A refresh that was held back while a sheet was open can go ahead now.
            if isClosed {
                model.refreshIfStoreChangedExternally()
            }
        }
    }
}

/// Resolves a sheet's identifier to its content. A task or list that was deleted while its sheet
/// was on its way gets a short explanation instead of an empty form.
private struct SheetView: View {
    let sheet: AppRouter.Sheet
    @Environment(AppModel.self) private var model

    var body: some View {
        switch sheet {
        case .newItem(let source):
            TodoEditorSheet(mode: .new(source))
        case .editItem(let id):
            if let item = try? model.repository.item(id: id) {
                TodoEditorSheet(mode: .edit(item))
            } else {
                MissingContentView(what: "task")
            }
        case .newList:
            ListEditorSheet(list: nil)
        case .editList(let id):
            if let list = try? model.repository.list(id: id) {
                ListEditorSheet(list: list)
            } else {
                MissingContentView(what: "list")
            }
        case .focus(let id):
            if let item = try? model.repository.item(id: id) {
                FocusSheet(item: item)
            } else {
                MissingContentView(what: "task")
            }
        case .insights:
            InsightsSheet()
        case .settings:
            SettingsSheet()
        }
    }
}

private struct MissingContentView: View {
    let what: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView {
            Label("No Longer Here", systemImage: "questionmark.folder")
        } description: {
            Text("This \(what) has been deleted.")
        } actions: {
            Button("Close") { dismiss() }
        }
        .presentationDetents([.medium])
    }
}
