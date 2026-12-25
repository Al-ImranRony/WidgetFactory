import Foundation
import WidgetFactoryCore

/// Launch arguments understood by the app. UI tests and the screenshot script use them.
///
/// - `-inMemoryStore`: start with an empty store that is discarded on exit.
/// - `-seedSampleData`: fill an empty store with sample lists and tasks.
/// - `-skipSplash`: go straight to the home screen.
enum LaunchOptions {
    private static let arguments = ProcessInfo.processInfo.arguments

    static var skipsSplash: Bool { arguments.contains("-skipSplash") }
    static var seedsSampleData: Bool { arguments.contains(SampleData.launchArgument) }
}
