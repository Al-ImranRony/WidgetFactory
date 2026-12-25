import XCTest

/// Exercises the parts of the app that live outside it: the Home Screen widgets and the Live
/// Activity.
///
/// The test drives SpringBoard to put the widgets on the Home Screen, which is not a public
/// automation surface and changes between iOS versions. It therefore skips itself unless
/// `WIDGET_E2E=1` is set, and is run on demand with `Scripts/widget-e2e.sh`, which sets the
/// variable and starts from a clean install so the sample data is in a known state.
@MainActor
final class WidgetEndToEndUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let app = XCUIApplication()

    override func setUp() async throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["WIDGET_E2E"] == "1",
            "Rearranges the Home Screen; run it with Scripts/widget-e2e.sh.")
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
    }

    func testWidgetAndLiveActivityChangesReachTheApp() {
        // The widgets read the store in the App Group, so this run uses the real store rather
        // than the in-memory one the other UI tests use.
        app.launchArguments = ["-seedSampleData", "-skipSplash"]
        app.launch()
        XCTAssertTrue(app.buttons["newTaskButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.staticTexts["4 tasks left"].exists,
            "This test needs freshly seeded data. Run it through Scripts/widget-e2e.sh.")

        // MARK: Put the widgets on the Home Screen

        XCUIDevice.shared.press(.home)
        settle(1.5)
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 1.6)
        addWidget(pagesToSwipe: 1)  // Tasks, medium
        addWidget(pagesToSwipe: 3)  // Today's Progress, small
        let done = springboard.buttons["Done"]
        if done.waitForExistence(timeout: 3) { done.tap() }

        // MARK: Tick a task in the widget while the app is in the background

        let checkBox = springboard.buttons["Mark “Book dentist appointment” as done"]
        XCTAssertTrue(checkBox.waitForExistence(timeout: 10), "The Tasks widget is not showing the overdue task.")
        checkBox.tap()
        XCTAssertTrue(
            springboard.buttons["Mark “Book dentist appointment” as not done"].waitForExistence(timeout: 10),
            "The widget did not show the task as done after its check box was tapped.")

        // The app was suspended when the widget extension wrote to the store.
        app.activate()
        XCTAssertTrue(
            app.staticTexts["3 tasks left"].waitForExistence(timeout: 10),
            "The app did not pick up the change the widget made.")

        XCUIDevice.shared.press(.home)
        settle(4)  // Widget content cross-fades; wait for the picture, not just the accessibility tree.
        capture("10-widgets")

        // MARK: Finish a focus session from the Dynamic Island

        app.activate()
        app.buttons["smartList-today"].tap()
        app.staticTexts["Ship the widget release"].firstMatch.tap()
        XCTAssertTrue(app.buttons["saveTaskButton"].waitForExistence(timeout: 5))
        app.swipeUp()
        app.buttons["Start Focus Session"].tap()
        XCTAssertTrue(app.buttons["startFocusButton"].waitForExistence(timeout: 5))
        app.buttons["startFocusButton"].tap()
        XCTAssertTrue(app.buttons["endFocusButton"].waitForExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        settle(3)
        // A long press on the Dynamic Island expands the Live Activity.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.2)
        let islandDone = springboard.buttons["Done"]
        XCTAssertTrue(islandDone.waitForExistence(timeout: 5), "The expanded Live Activity has no Done button.")
        settle(1)
        capture("11-dynamic-island")
        islandDone.tap()
        settle(3)

        // The intent ran in the app's process in the background: the session is over and the
        // task is complete.
        app.activate()
        XCTAssertTrue(app.buttons["endFocusButton"].waitForNonExistence(timeout: 5), "The focus session is still running.")
        if app.buttons["Close"].exists { app.buttons["Close"].tap() }
        XCTAssertEqual(
            app.buttons["check-Ship the widget release"].label,
            "Mark “Ship the widget release” as not done",
            "Done in the Dynamic Island did not complete the task.")
    }

    // MARK: - Helpers

    /// Adds one of the app's widgets from the widget gallery. The Home Screen must already be in
    /// edit mode. The gallery lists the widgets in the order of the widget bundle, one size per
    /// page, so `pagesToSwipe` picks the widget and its size.
    private func addWidget(pagesToSwipe: Int) {
        let edit = springboard.buttons["Edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "The Home Screen is not in edit mode.")
        edit.tap()
        let addWidget = springboard.buttons["Add Widget"]
        XCTAssertTrue(addWidget.waitForExistence(timeout: 5))
        addWidget.tap()

        let search = springboard.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("WidgetFactory")

        // Right after an install the system is still indexing the app's widgets, and a search
        // that came up empty is not refreshed on its own: search again until they appear.
        let result = springboard.cells["WidgetFactory"].firstMatch
        var attempts = 0
        while !result.waitForExistence(timeout: 8), attempts < 5 {
            attempts += 1
            let clear = springboard.buttons["Clear text"]
            if clear.exists { clear.tap() }
            search.typeText("WidgetFactory")
        }
        XCTAssertTrue(result.exists, "The app's widgets are not in the gallery.")
        result.tap()
        settle(1.5)

        for _ in 0..<pagesToSwipe {
            springboard.swipeLeft()
            settle(0.6)
        }
        let confirm = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        settle(1.5)
    }

    /// Waits for an animation that leaves nothing in the accessibility tree to wait on.
    private func settle(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
