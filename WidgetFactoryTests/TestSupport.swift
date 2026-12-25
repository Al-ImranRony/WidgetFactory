import Foundation
import SwiftData
import UserNotifications
import WidgetFactoryCore
@testable import WidgetFactory

/// Stands in for the notification system and remembers what it was asked to do.
@MainActor
final class RecordingReminders: ReminderScheduling {
    enum Call: Equatable {
        case reconcile(id: UUID, isCompleted: Bool, reminderDate: Date?, mayAskPermission: Bool)
        case cancel(id: UUID)
    }

    var authorizationStatus: UNAuthorizationStatus = .authorized
    private(set) var calls: [Call] = []
    private(set) var onResponse: ((ReminderResponse) -> Void)?

    func configure(onResponse: @escaping (ReminderResponse) -> Void) {
        self.onResponse = onResponse
    }

    func refreshAuthorizationStatus() async {}

    func ensureAuthorized() async -> Bool { true }

    func reconcile(id: UUID, title: String, isCompleted: Bool, reminderDate: Date?, mayAskPermission: Bool) {
        calls.append(
            .reconcile(id: id, isCompleted: isCompleted, reminderDate: reminderDate, mayAskPermission: mayAskPermission))
    }

    func cancel(id: UUID) {
        calls.append(.cancel(id: id))
    }

    /// Acts as if the user had responded to a notification.
    func simulate(_ response: ReminderResponse) {
        onResponse?(response)
    }
}

/// Stands in for Live Activities.
@MainActor
final class RecordingFocusPresenter: FocusActivityPresenting {
    private(set) var presented: [FocusSessionController.Session] = []
    private(set) var dismissCount = 0
    var leftoverSession: FocusSessionController.Session?

    func present(_ session: FocusSessionController.Session, colorHex: String) {
        presented.append(session)
    }

    func dismissAll() {
        dismissCount += 1
    }

    func runningSession() -> FocusSessionController.Session? {
        leftoverSession
    }
}

/// Answers every request with the same canned response.
struct StubHTTPClient: HTTPClient {
    var status = 200
    var body = ""
    var failure: URLError?

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        if let failure { throw failure }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

/// An `AppModel` on a private store, with recording stand-ins for the services around it.
@MainActor
struct TestEnvironment {
    /// Every container made for a test, kept until the process exits.
    ///
    /// A `ModelContext` does not keep its container alive, and `TodoStore.uiContext` is
    /// process-wide, so a context can outlive the test that made it. Holding the containers means
    /// such a context is stale rather than dangling.
    private static var containers: [ModelContainer] = []

    /// Removes the on-disk stores earlier runs left in the temporary directory. Stores are not
    /// deleted at the end of a test for the same reason the containers are kept.
    private static let removeLeftovers: Void = {
        let files = FileManager.default
        let leftovers = (try? files.contentsOfDirectory(at: .temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in leftovers where url.lastPathComponent.hasPrefix(directoryPrefix) {
            try? files.removeItem(at: url)
        }
    }()

    private static let directoryPrefix = "WidgetFactoryTests-"

    let model: AppModel
    let router = AppRouter()
    let reminders = RecordingReminders()
    let focusPresenter = RecordingFocusPresenter()
    let sharedState: SharedState
    let container: ModelContainer
    /// The directory of an on-disk store, or `nil` for an in-memory one.
    let directory: URL?

    /// - Parameter startsModel: Pass `false` to put data in the store before the model's launch
    ///   work runs, then call `model.start(router:)` yourself.
    init(onDisk: Bool = false, startsModel: Bool = true) throws {
        Self.removeLeftovers

        let suite = Self.directoryPrefix + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        sharedState = SharedState(defaults: defaults)

        directory = onDisk ? URL.temporaryDirectory.appending(path: suite) : nil
        container = try TodoStore.makeContainer(inMemory: !onDisk, groupContainerURL: directory)
        Self.containers.append(container)
        model = AppModel(
            container: container,
            sharedState: sharedState,
            notifications: reminders,
            focus: FocusSessionController(presenter: focusPresenter, defaults: defaults),
            refreshShortcutPhrases: {}
        )
        if startsModel {
            model.start(router: router)
        }
    }

    /// A `UserDefaults` suite that no other test or the app itself reads.
    static func isolatedDefaults() -> UserDefaults {
        let suite = directoryPrefix + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func draft(_ title: String, for source: ListSource? = nil) -> TodoDraft {
        var draft = TodoDraft(defaultsFor: source)
        draft.title = title
        return draft
    }
}
