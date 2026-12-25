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
    struct Session: Equatable {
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

    init(presenter: any FocusActivityPresenting = LiveActivityPresenter()) {
        self.presenter = presenter
    }

    func start(itemID: UUID, title: String, colorHex: String, minutes: Int, now: Date = .now) {
        let session = Session(
            itemID: itemID, title: title, startedAt: now,
            endsAt: now.addingTimeInterval(TimeInterval(minutes) * 60))
        self.session = session
        presenter.present(session, colorHex: colorHex)
    }

    /// Ends the session and its Live Activity. Returns `nil` when no session is running.
    func finish(now: Date = .now) -> Outcome? {
        guard let session else { return nil }
        self.session = nil
        presenter.dismissAll()

        let elapsed = min(now, session.endsAt).timeIntervalSince(session.startedAt)
        return Outcome(itemID: session.itemID, elapsedSeconds: max(0, Int(elapsed)))
    }

    /// Picks a session back up after the app was terminated while its Live Activity kept running.
    func restore() {
        guard session == nil else { return }
        session = presenter.runningSession()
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
