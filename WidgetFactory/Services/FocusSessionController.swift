import ActivityKit
import Foundation
import WidgetFactoryCore

/// Shows a focus session outside the app. The real implementation uses a Live Activity; tests
/// substitute one that records what it was asked to do.
@MainActor
protocol FocusActivityPresenting {
    /// Shows the session, replacing whatever was shown before.
    func present(_ session: FocusSessionController.Session, colorHex: String)
    func dismissAll()
    /// The session of a Live Activity that outlived the app, if there is one.
    func runningSession() -> FocusSessionController.Session?
}

/// Runs one focus session at a time and mirrors it in a Live Activity.
@MainActor
@Observable
final class FocusSessionController {
    struct Session: Equatable, Codable {
        let itemID: UUID
        let title: String
        let startedAt: Date
        let endsAt: Date

        var duration: TimeInterval { endsAt.timeIntervalSince(startedAt) }

        func remaining(at date: Date) -> TimeInterval {
            max(0, endsAt.timeIntervalSince(date))
        }

        /// From 0 at the start to 1 when the time is up.
        func progress(at date: Date) -> Double {
            guard duration > 0 else { return 1 }
            return min(max(date.timeIntervalSince(startedAt) / duration, 0), 1)
        }

        func isOver(at date: Date) -> Bool {
            date >= endsAt
        }
    }

    struct Outcome: Equatable {
        let itemID: UUID
        /// Time spent, capped at the planned length of the session.
        let elapsedSeconds: Int
    }

    private(set) var session: Session?

    @ObservationIgnored private let presenter: any FocusActivityPresenting
    @ObservationIgnored private let defaults: UserDefaults

    private static let storageKey = "focus.session"

    /// - Parameter defaults: Where the running session is recorded so it survives the app being
    ///   terminated. The Live Activity alone is not enough: the user can dismiss it, and Live
    ///   Activities can be switched off altogether.
    init(presenter: any FocusActivityPresenting = LiveActivityPresenter(), defaults: UserDefaults = .standard) {
        self.presenter = presenter
        self.defaults = defaults
    }

    /// Starts a session, replacing any that is running. To keep the earlier session's time, call
    /// `finish()` first; `AppModel.startFocus` does.
    func start(itemID: UUID, title: String, colorHex: String, minutes: Int, now: Date = .now) {
        let session = Session(
            itemID: itemID, title: title, startedAt: now,
            endsAt: now.addingTimeInterval(TimeInterval(minutes) * 60))
        self.session = session
        store(session)
        presenter.present(session, colorHex: colorHex)
    }

    /// Ends the session and removes any Live Activity, including one left over from a session
    /// this controller no longer knows about. Returns `nil` when no session was running.
    func finish(now: Date = .now) -> Outcome? {
        presenter.dismissAll()
        guard let session else { return nil }
        self.session = nil
        store(nil)

        let elapsed = min(now, session.endsAt).timeIntervalSince(session.startedAt)
        return Outcome(itemID: session.itemID, elapsedSeconds: max(0, Int(elapsed)))
    }

    /// Picks a session back up after the app was terminated while it was running.
    func restore() {
        guard session == nil else { return }
        if let data = defaults.data(forKey: Self.storageKey),
            let stored = try? JSONDecoder().decode(Session.self, from: data)
        {
            session = stored
        } else if let running = presenter.runningSession() {
            session = running
            store(running)
        }
    }

    private func store(_ session: Session?) {
        if let session, let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: Self.storageKey)
        } else {
            defaults.removeObject(forKey: Self.storageKey)
        }
    }
}

/// Presents focus sessions as Live Activities with ActivityKit.
struct LiveActivityPresenter: FocusActivityPresenting {
    func present(_ session: FocusSessionController.Session, colorHex: String) {
        // Note which activities to end before requesting the new one, so it is not ended too.
        dismissAll()

        // Live Activities can be switched off in Settings. The session still runs in the app.
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = FocusActivityAttributes(
            itemID: session.itemID.uuidString, title: session.title, colorHex: colorHex)
        let state = FocusActivityAttributes.ContentState(startedAt: session.startedAt, endsAt: session.endsAt)
        _ = try? Activity.request(
            attributes: attributes,
            content: ActivityContent(state: state, staleDate: session.endsAt),
            pushType: nil
        )
    }

    func dismissAll() {
        let ids = FocusActivityAttributes.runningActivityIDs
        guard !ids.isEmpty else { return }
        Task {
            await FocusActivityAttributes.endActivities(withIDs: ids)
        }
    }

    func runningSession() -> FocusSessionController.Session? {
        for activity in Activity<FocusActivityAttributes>.activities {
            guard
                activity.activityState == .active || activity.activityState == .stale,
                let itemID = UUID(uuidString: activity.attributes.itemID)
            else { continue }
            let state = activity.content.state
            return FocusSessionController.Session(
                itemID: itemID, title: activity.attributes.title,
                startedAt: state.startedAt, endsAt: state.endsAt)
        }
        return nil
    }
}
