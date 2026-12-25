import ActivityKit
import Foundation

/// The data behind a focus session's Live Activity.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startedAt: Date
        var endsAt: Date
    }

    /// The task's identifier as a UUID string.
    var itemID: String
    var title: String
    /// The colour of the task's list, as `#RRGGBB`.
    var colorHex: String
}

extension FocusActivityAttributes {
    /// The identifiers of the focus Live Activities that are currently running.
    static var runningActivityIDs: Set<String> {
        Set(Activity<FocusActivityAttributes>.activities.map(\.id))
    }

    /// Ends the Live Activities with the given identifiers.
    ///
    /// `Activity` is not sendable, so the activities are looked up again here, off the main
    /// actor, instead of being passed in.
    nonisolated static func endActivities(withIDs ids: Set<String>) async {
        for activity in Activity<FocusActivityAttributes>.activities where ids.contains(activity.id) {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
