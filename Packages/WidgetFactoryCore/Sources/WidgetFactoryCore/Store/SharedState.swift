import Foundation

/// Small pieces of state the app and its extensions pass to each other through the App Group's
/// `UserDefaults`.
public struct SharedState: @unchecked Sendable {
    // `UserDefaults` is documented as thread-safe; the struct holds nothing else.
    private let defaults: UserDefaults

    private enum Key {
        static let changeToken = "store.changeToken"
        static let pendingDeepLink = "navigation.pendingDeepLink"
    }

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public static let shared = SharedState(
        defaults: UserDefaults(suiteName: TodoStore.appGroupID) ?? .standard
    )

    /// Posted in-process when `requestNavigation(to:)` is called, so an app that is already on
    /// screen can react without waiting for a scene-phase change.
    public static let navigationRequested = Notification.Name("SharedState.navigationRequested")

    // MARK: - Store changes made outside the app

    /// Changes every time an extension writes to the store. The app compares it with the value it
    /// last saw to decide whether to re-read the store when it comes back to the foreground.
    public var changeToken: Double {
        defaults.double(forKey: Key.changeToken)
    }

    public func markStoreChanged(at date: Date = .now) {
        defaults.set(date.timeIntervalSinceReferenceDate, forKey: Key.changeToken)
    }

    // MARK: - Navigation requested by an App Intent

    /// Asks the app to open a destination the next time it is active.
    public func requestNavigation(to link: DeepLink) {
        defaults.set(link.url.absoluteString, forKey: Key.pendingDeepLink)
        NotificationCenter.default.post(name: Self.navigationRequested, object: nil)
    }

    /// Returns the pending destination, if any, and clears it.
    public func takePendingNavigation() -> DeepLink? {
        guard let string = defaults.string(forKey: Key.pendingDeepLink) else { return nil }
        defaults.removeObject(forKey: Key.pendingDeepLink)
        return URL(string: string).flatMap(DeepLink.init(url:))
    }
}
