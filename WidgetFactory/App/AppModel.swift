import SwiftData
import SwiftUI
import WidgetFactoryCore
import WidgetKit

/// The app's single entry point for changing data.
///
/// Views read with `@Query` and write through here, so every change gets the same follow-up:
/// the task's reminder is reconciled and the widgets are told to reload.
@MainActor
@Observable
final class AppModel {
    /// The context the views read from.
    private(set) var context: ModelContext
    /// Increases each time `context` is replaced.
    private(set) var storeGeneration = 0
    /// Increases when the calendar day changes. Views that show "today" read it so they are
    /// redrawn at midnight even if no task was touched.
    private(set) var dayStamp = 0
    /// A message for the alert shown when an operation fails.
    var errorMessage: String?

    let notifications: any ReminderScheduling
    let focus: FocusSessionController

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let sharedState: SharedState
    @ObservationIgnored private var lastSeenChangeToken: Double
    /// Tells the system that the names usable in "Open <list>" phrases may have changed.
    @ObservationIgnored private let refreshShortcutPhrases: () -> Void

    init(
        container: ModelContainer = TodoStore.shared,
        sharedState: SharedState = .shared,
        notifications: (any ReminderScheduling)? = nil,
        focus: FocusSessionController? = nil,
        refreshShortcutPhrases: @escaping () -> Void = { WidgetFactoryShortcuts.updateAppShortcutParameters() }
    ) {
        self.container = container
        self.sharedState = sharedState
        self.refreshShortcutPhrases = refreshShortcutPhrases
        self.notifications = notifications ?? NotificationService()
        self.focus = focus ?? FocusSessionController()
        context = container.mainContext
        lastSeenChangeToken = sharedState.changeToken
        TodoStore.uiContext = context
    }

    var repository: TodoRepository {
        TodoRepository(context: context)
    }

    /// Wires the model to the services around it. Called once, at launch.
    func start(router: AppRouter) {
        notifications.configure { [weak self, weak router] response in
            guard let self, let router else { return }
            handle(response, router: router)
        }
        AppBridge.storeDidChange = { [weak self] in self?.storeDidChangeFromIntent() }
        AppBridge.endFocusSession = { [weak self] markDone in self?.endFocus(markDone: markDone) }

        if TodoStore.isUsingTemporaryStore {
            errorMessage = "Your saved tasks could not be opened, so the app has started empty. Nothing has been deleted, but changes you make now will not be kept."
        }
        if LaunchOptions.seedsSampleData {
            perform { try SampleData.seedIfEmpty(repository) }
            reloadWidgets()
        }

        // A widget may have completed tasks while the app was not running at all. The change
        // token is no help then, so reminders are brought in line with the store at every launch.
        reconcileAllReminders()

        focus.restore()
        if let session = focus.session, session.isOver(at: .now) {
            // The timer ran out while the app was away. Credit the time; leave the task open.
            endFocus(markDone: false)
        }
        refreshShortcutPhrases()
    }

    // MARK: - Tasks

    @discardableResult
    func add(_ draft: TodoDraft) -> TodoItem? {
        perform {
            let item = try repository.addItem(from: draft)
            itemDidChange(item)
            return item
        }
    }

    /// Adds a task from the quick-add field of a list, so that it lands in that list.
    func quickAdd(title: String, in source: ListSource) {
        var draft = TodoDraft(defaultsFor: source)
        draft.title = title
        add(draft)
    }

    func update(_ item: TodoItem, with draft: TodoDraft) {
        perform {
            try repository.apply(draft, to: item)
            itemDidChange(item)
        }
    }

    func toggle(_ item: TodoItem) {
        setCompleted(item, !item.isCompleted)
    }

    func setCompleted(_ item: TodoItem, _ completed: Bool) {
        perform {
            try repository.setCompleted(item, completed)
            itemDidChange(item)
        }
    }

    func toggleStar(_ item: TodoItem) {
        perform {
            try repository.setStarred(item, !item.isStarred)
            reloadWidgets()
        }
    }

    func delete(_ item: TodoItem) {
        let id = item.id
        perform {
            try repository.delete(item)
            didDeleteItems(withIDs: [id])
        }
    }

    /// Deletes every completed task and returns how many there were.
    @discardableResult
    func clearCompleted() -> Int {
        let removed = perform { try repository.deleteCompleted() } ?? []
        didDeleteItems(withIDs: removed)
        return removed.count
    }

    // MARK: - Lists

    func addList(name: String, symbol: String, colorHex: String) {
        perform {
            try repository.addList(name: name, symbol: symbol, colorHex: colorHex)
            listsDidChange()
        }
    }

    func updateList(_ list: TodoList, name: String, symbol: String, colorHex: String) {
        perform {
            try repository.updateList(list, name: name, symbol: symbol, colorHex: colorHex)
            listsDidChange()
        }
    }

    func deleteList(_ list: TodoList) {
        let itemIDs = list.items.map(\.id)
        perform {
            try repository.deleteList(list)
            didDeleteItems(withIDs: itemIDs)
            listsDidChange()
        }
    }

    // MARK: - Sample import

    /// Fetches sample tasks and adds the ones that are new. Returns how many were added.
    func importSamples(using api: TodoAPI = TodoAPI()) async -> Result<Int, APIError> {
        let remote: [RemoteTodo]
        do {
            remote = try await api.fetchTodos()
        } catch {
            return .failure(error)
        }
        let added = perform { try repository.importRemote(remote) } ?? 0
        reloadWidgets()
        return .success(added)
    }

    // MARK: - Focus sessions

    func startFocus(on item: TodoItem, minutes: Int) {
        // A session that is already running, on this task or another, is closed first so the
        // time spent in it is kept.
        endFocus(markDone: false)
        focus.start(
            itemID: item.id,
            title: item.title,
            colorHex: item.list?.colorHex ?? SmartList.today.colorHex,
            minutes: minutes
        )
    }

    /// Ends the running session, credits the time to its task and optionally completes the task.
    func endFocus(markDone: Bool) {
        guard let outcome = focus.finish() else { return }
        perform {
            guard let item = try repository.item(id: outcome.itemID) else { return }
            try repository.addFocus(seconds: outcome.elapsedSeconds, to: item)
            if markDone {
                try repository.setCompleted(item, true)
            }
            itemDidChange(item)
        }
    }

    // MARK: - Navigation

    /// Follows a deep link, ignoring one whose task or list no longer exists.
    func open(_ link: DeepLink, router: AppRouter) {
        guard (try? repository.canOpen(link)) == true else { return }
        router.open(link)
    }

    func consumePendingNavigation(router: AppRouter) {
        guard let link = sharedState.takePendingNavigation() else { return }
        open(link, router: router)
    }

    // MARK: - Scene life cycle

    /// Called at midnight and after the clock or time zone changes.
    func dayDidChange() {
        dayStamp += 1
        reloadWidgets()
    }

    func sceneDidBecomeActive(router: AppRouter) {
        refreshIfStoreChangedExternally(isEditing: router.sheet != nil)
        consumePendingNavigation(router: router)
        Task { await notifications.refreshAuthorizationStatus() }
    }

    /// Picks up changes a widget made while the app was not in front.
    ///
    /// The widget extension writes to the same store from another process. Objects this process
    /// already fetched would keep their old values, so the context is replaced with a fresh one
    /// and every query re-reads through it.
    ///
    /// - Parameter isEditing: Whether a sheet is open. A sheet holds the object it is editing, and
    ///   that object belongs to the current context, so the swap waits until the sheet closes;
    ///   `MainView` calls this again then.
    func refreshIfStoreChangedExternally(isEditing: Bool = false) {
        let token = sharedState.changeToken
        guard token != lastSeenChangeToken, !isEditing else { return }
        lastSeenChangeToken = token

        context = ModelContext(container)
        TodoStore.uiContext = context
        storeGeneration += 1
        reconcileAllReminders()
    }

    // MARK: - Private

    /// Runs a throwing operation, turning a failure into an alert instead of a crash.
    @discardableResult
    private func perform<T>(_ work: () throws -> T) -> T? {
        do {
            return try work()
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Follow-up for a change the user just made to one task.
    private func itemDidChange(_ item: TodoItem) {
        notifications.reconcile(
            id: item.id, title: item.title, isCompleted: item.isCompleted,
            reminderDate: item.reminderDate, mayAskPermission: true)
        reloadWidgets()
    }

    /// Follow-up for tasks that no longer exist: their reminders go, and so does a focus session
    /// that was running on one of them.
    private func didDeleteItems(withIDs ids: [UUID]) {
        ids.forEach(notifications.cancel(id:))
        if let session = focus.session, ids.contains(session.itemID) {
            _ = focus.finish()
        }
        reloadWidgets()
    }

    private func storeDidChangeFromIntent() {
        reconcileAllReminders()
    }

    /// Brings every reminder in line with the store after a change made elsewhere. This is
    /// housekeeping, not a response to something the user did here, so it never asks for
    /// notification permission.
    private func reconcileAllReminders() {
        guard let items = try? repository.allItems() else { return }
        for item in items where item.reminderDate != nil {
            notifications.reconcile(
                id: item.id, title: item.title, isCompleted: item.isCompleted,
                reminderDate: item.reminderDate, mayAskPermission: false)
        }
    }

    private func reloadWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func listsDidChange() {
        reloadWidgets()
        refreshShortcutPhrases()
    }

    private func handle(_ response: ReminderResponse, router: AppRouter) {
        switch response {
        case .open(let id):
            open(.item(id), router: router)
        case .markDone(let id):
            guard let item = try? repository.item(id: id) else { return }
            setCompleted(item, true)
        case .snooze(let id):
            perform {
                guard let item = try repository.item(id: id) else { return }
                try repository.setReminder(item, ReminderPlanner.snoozeDate())
                itemDidChange(item)
            }
        }
    }
}
