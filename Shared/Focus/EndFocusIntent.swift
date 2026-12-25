import ActivityKit
import AppIntents

/// Ends the focus session from its Live Activity. As a `LiveActivityIntent` it always runs inside
/// the app, which is launched in the background if needed.
struct EndFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End Focus Session"
    static let description = IntentDescription("Ends the running focus session.")
    static let isDiscoverable = false

    @Parameter(title: "Mark the task as done", default: false)
    var markDone: Bool

    init() {}

    init(markDone: Bool) {
        self.markDone = markDone
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let endFocusSession = AppBridge.endFocusSession {
            endFocusSession(markDone)
        } else {
            await FocusActivityAttributes.endActivities(withIDs: FocusActivityAttributes.runningActivityIDs)
        }
        return .result()
    }
}
