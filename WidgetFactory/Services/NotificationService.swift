import Foundation
import UserNotifications
import WidgetFactoryCore

/// What the user did with a reminder notification.
enum ReminderResponse: Sendable {
    case open(UUID)
    case markDone(UUID)
    case snooze(UUID)
}

/// What the app needs from the reminder system. `NotificationService` is the real one; tests use
/// a stand-in that records calls, so no permission prompt or real notification is involved.
@MainActor
protocol ReminderScheduling: AnyObject {
    var authorizationStatus: UNAuthorizationStatus { get }

    /// Registers the notification actions and starts listening for responses.
    func configure(onResponse: @escaping (ReminderResponse) -> Void)
    func refreshAuthorizationStatus() async
    /// Asks for permission the first time it is needed. Returns whether reminders can be shown.
    @discardableResult func ensureAuthorized() async -> Bool
    /// Makes the pending notification for a task match the task: scheduled if it is open and has
    /// a reminder ahead of now, removed otherwise.
    ///
    /// - Parameter mayAskPermission: Whether the system's permission prompt may be shown. Pass
    ///   `true` only when the user has just acted on this task; housekeeping passes `false`, so
    ///   the prompt never appears out of the blue.
    func reconcile(id: UUID, title: String, isCompleted: Bool, reminderDate: Date?, mayAskPermission: Bool)
    func cancel(id: UUID)
}

/// Schedules and cancels task reminders as local notifications, and reports what the user does
/// with them. One pending notification per task, identified by the task's UUID.
@MainActor
@Observable
final class NotificationService: NSObject, ReminderScheduling {
    private enum Identifier {
        static let category = "TASK_REMINDER"
        static let done = "TASK_REMINDER_DONE"
        static let snooze = "TASK_REMINDER_SNOOZE"
    }

    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    @ObservationIgnored private var onResponse: ((ReminderResponse) -> Void)?
    /// Scheduling waits for the permission check, so it can finish after a newer request for the
    /// same task. These tokens let it notice and stand down.
    @ObservationIgnored private var requests = SupersedingTokens<UUID>()

    private var center: UNUserNotificationCenter { .current() }

    func configure(onResponse: @escaping (ReminderResponse) -> Void) {
        self.onResponse = onResponse
        center.delegate = self

        let done = UNNotificationAction(identifier: Identifier.done, title: "Mark Done")
        let snooze = UNNotificationAction(identifier: Identifier.snooze, title: "Snooze 1 Hour")
        let category = UNNotificationCategory(
            identifier: Identifier.category, actions: [done, snooze], intentIdentifiers: [])
        center.setNotificationCategories([category])
    }

    func refreshAuthorizationStatus() async {
        authorizationStatus = await center.notificationSettings().authorizationStatus
    }

    @discardableResult
    func ensureAuthorized() async -> Bool {
        await refreshAuthorizationStatus()
        if authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
        }
        return authorizationStatus == .authorized || authorizationStatus == .provisional
    }

    func reconcile(id: UUID, title: String, isCompleted: Bool, reminderDate: Date?, mayAskPermission: Bool) {
        switch ReminderPlanner.action(isCompleted: isCompleted, reminderDate: reminderDate) {
        case .cancel:
            cancel(id: id)
        case .schedule(let date):
            let token = requests.begin(id)
            Task {
                guard await isAuthorized(askingIfNeeded: mayAskPermission) else { return }
                // The task may have been completed, deleted or rescheduled while this waited.
                guard requests.isCurrent(token, for: id) else { return }
                schedule(id: id, title: title, at: date)
            }
        }
    }

    private func isAuthorized(askingIfNeeded: Bool) async -> Bool {
        if askingIfNeeded {
            return await ensureAuthorized()
        }
        await refreshAuthorizationStatus()
        return authorizationStatus == .authorized || authorizationStatus == .provisional
    }

    func cancel(id: UUID) {
        _ = requests.begin(id)
        center.removePendingNotificationRequests(withIdentifiers: [id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [id.uuidString])
    }

    private func schedule(id: UUID, title: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = "Reminder from Daily Do"
        content.sound = .default
        content.categoryIdentifier = Identifier.category

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        // Adding a request with an identifier that is already pending replaces the old one.
        let request = UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger)
        center.add(request)
    }

    private func handle(identifier: String, action: String) {
        guard let id = UUID(uuidString: identifier) else { return }
        switch action {
        case Identifier.done: onResponse?(.markDone(id))
        case Identifier.snooze: onResponse?(.snooze(id))
        case UNNotificationDefaultActionIdentifier: onResponse?(.open(id))
        default: break
        }
    }
}

extension NotificationService: UNUserNotificationCenterDelegate {
    // The system calls these off the main actor, so they are nonisolated and hop over with
    // plain strings instead of the non-sendable notification objects.

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let identifier = response.notification.request.identifier
        let action = response.actionIdentifier
        await MainActor.run {
            handle(identifier: identifier, action: action)
        }
    }
}
