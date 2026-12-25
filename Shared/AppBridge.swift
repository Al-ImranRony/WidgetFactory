import Foundation

/// Hooks the app installs at launch.
///
/// The App Intents in `Shared/` are compiled into both the app and the widget extension, and the
/// system decides which process runs them. When one runs inside the app it uses these hooks to
/// reach app-only services (reminders, the focus session); inside the extension they are `nil`.
@MainActor
enum AppBridge {
    /// Call after an intent has changed the store from inside the app's process.
    static var storeDidChange: (() -> Void)?

    /// Ends the running focus session, optionally completing its task.
    static var endFocusSession: ((_ markDone: Bool) -> Void)?
}
