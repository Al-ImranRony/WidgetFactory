import Foundation
import SwiftData
import UserNotifications
import WidgetFactoryCore
@testable import WidgetFactory

/// Stands in for the notification system and remembers what it was asked to do.
@MainActor
final class RecordingReminders: ReminderScheduling {
    enum Call: Equatable {
        case reconcile(id: UUID, isCompleted: Bool, reminderDate: Date?)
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

    func reconcile(id: UUID, title: String, isCompleted: Bool, reminderDate: Date?) {
        calls.append(.reconcile(id: id, isCompleted: isCompleted, reminderDate: reminderDate))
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
    let model: AppModel
    let router = AppRouter()
    let reminders = RecordingReminders()
    let focusPresenter = RecordingFocusPresenter()
    let sharedState: SharedState
    let container: ModelContainer
    /// The directory of an on-disk store, or `nil` for an in-memory one.
    let directory: URL?

    init(onDisk: Bool = false) throws {
        let suite = "WidgetFactoryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        sharedState = SharedState(defaults: defaults)

        directory = onDisk ? URL.temporaryDirectory.appending(path: suite) : nil
        container = try TodoStore.makeContainer(inMemory: !onDisk, groupContainerURL: directory)
        model = AppModel(
            container: container,
            sharedState: sharedState,
            notifications: reminders,
            focus: FocusSessionController(presenter: focusPresenter)
        )
        model.start(router: router)
    }

    func draft(_ title: String, for source: ListSource? = nil) -> TodoDraft {
        var draft = TodoDraft(defaultsFor: source)
        draft.title = title
        return draft
    }

    func cleanUp() {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }
}
