import Foundation
import SwiftData

/// Creates and vends the SwiftData container the app, the widget extension and the App Intents
/// all read and write.
public enum TodoStore {
    /// The App Group that holds the shared store. It must match the entitlement on both targets.
    public static let appGroupID = "group.com.ron.WidgetFactory"

    /// Launch argument that makes `shared` an empty in-memory store. Used by UI tests.
    public static let inMemoryLaunchArgument = "-inMemoryStore"

    static let storeFileName = "WidgetFactory.store"

    /// The process-wide container.
    ///
    /// If the store on disk cannot be opened the app falls back to an in-memory store, so a
    /// corrupted file costs the user their session's changes rather than the ability to launch.
    public static let shared: ModelContainer = {
        let inMemory = ProcessInfo.processInfo.arguments.contains(inMemoryLaunchArgument)
        if let container = try? makeContainer(inMemory: inMemory, groupContainerURL: groupContainerURL) {
            return container
        }
        do {
            return try makeContainer(inMemory: true, groupContainerURL: nil)
        } catch {
            fatalError("Could not create even an in-memory store: \(error)")
        }
    }()

    /// The App Group's directory, or `nil` when the build has no App Group entitlement.
    public static var groupContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    /// Where the store lives: inside the App Group when there is one, otherwise in the process's
    /// own Application Support directory. In the second case the widget cannot see the app's
    /// data, but the app itself keeps working.
    public static func storeURL(groupContainerURL: URL?) -> URL {
        let directory = groupContainerURL ?? URL.applicationSupportDirectory
        return directory.appending(path: storeFileName)
    }

    public static func makeContainer(inMemory: Bool, groupContainerURL: URL?) throws -> ModelContainer {
        let schema = Schema([TodoItem.self, TodoList.self])
        let configuration: ModelConfiguration
        if inMemory {
            // A unique name keeps separate in-memory containers from sharing one store.
            configuration = ModelConfiguration(UUID().uuidString, schema: schema, isStoredInMemoryOnly: true)
        } else {
            let url = storeURL(groupContainerURL: groupContainerURL)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            configuration = ModelConfiguration("WidgetFactory", schema: schema, url: url)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    // MARK: - Contexts

    /// The context the app's views are reading from. The app sets this at launch and whenever it
    /// replaces its context; extensions leave it `nil`.
    @MainActor public static var uiContext: ModelContext?

    /// The context an App Intent should use for one unit of work.
    ///
    /// Inside the app this is the context the views observe, so the screen updates immediately.
    /// Inside an extension it is a brand-new context: extension processes are kept alive between
    /// widget reloads, and a long-lived context there would keep serving objects it cached before
    /// the app last changed them.
    @MainActor
    public static func operationContext() -> ModelContext {
        uiContext ?? ModelContext(shared)
    }
}
