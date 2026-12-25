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
    /// damaged file costs the user this session's changes rather than the ability to launch.
    /// `isUsingTemporaryStore` reports when that happened so the app can say so.
    public static var shared: ModelContainer { opened.container }

    /// `true` when the store on disk could not be opened and `shared` is an in-memory stand-in.
    /// The file on disk is left untouched in that case.
    public static var isUsingTemporaryStore: Bool { opened.isTemporary }

    private struct Opened {
        let container: ModelContainer
        let isTemporary: Bool
    }

    private static let opened: Opened = {
        let inMemory = ProcessInfo.processInfo.arguments.contains(inMemoryLaunchArgument)
        if let container = try? makeContainer(inMemory: inMemory, groupContainerURL: groupContainerURL) {
            return Opened(container: container, isTemporary: false)
        }
        do {
            return Opened(container: try makeContainer(inMemory: true, groupContainerURL: nil), isTemporary: true)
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
        let schema = Schema(versionedSchema: TodoSchemaV1.self)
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
        return try ModelContainer(for: schema, migrationPlan: TodoMigrationPlan.self, configurations: [configuration])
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
