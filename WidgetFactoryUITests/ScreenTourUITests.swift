import XCTest

/// Walks through every screen with the sample data loaded and keeps a screenshot of each.
///
/// It serves two purposes: a smoke test that every screen opens, and the source of the images in
/// the README (see `Scripts/screenshots.sh`).
@MainActor
final class ScreenTourUITests: XCTestCase {
    private var app: XCUIApplication!
    private var originalAppearance = XCUIDevice.Appearance.unspecified

    override func setUp() async throws {
        continueAfterFailure = false
        originalAppearance = XCUIDevice.shared.appearance
        XCUIDevice.shared.appearance = .light

        app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-seedSampleData", "-skipSplash"]
        app.launch()
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = originalAppearance
    }

    func testTourOfEveryScreen() {
        // Home
        XCTAssertTrue(app.buttons["newTaskButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["4 tasks left"].exists, "The sample data has four open tasks due today or overdue.")
        capture("01-home")

        // A smart list
        app.buttons["smartList-today"].tap()
        XCTAssertTrue(app.navigationBars["Do Today"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Overdue"].exists)
        capture("02-do-today")

        // The editor for an existing task
        app.staticTexts["Ship the widget release"].tap()
        XCTAssertTrue(app.buttons["saveTaskButton"].waitForExistence(timeout: 5))
        capture("03-task-editor")

        // A focus session, started from the editor
        let startFocus = app.buttons["Start Focus Session"]
        if !startFocus.isHittable { app.swipeUp() }
        startFocus.tap()
        XCTAssertTrue(app.buttons["startFocusButton"].waitForExistence(timeout: 5))
        capture("04-focus-setup")

        app.buttons["startFocusButton"].tap()
        XCTAssertTrue(app.buttons["endFocusButton"].waitForExistence(timeout: 5))
        capture("05-focus")

        app.buttons["endFocusButton"].tap()
        XCTAssertTrue(app.buttons["startFocusButton"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()

        // Back home
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["newTaskButton"].waitForExistence(timeout: 5))

        // Insights
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
        capture("06-insights")
        app.buttons["Done"].tap()

        // Making a list
        app.buttons["newListButton"].tap()
        let name = app.textFields["listNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Travel\n")
        app.buttons["airplane"].tap()
        capture("07-new-list")
        app.buttons["Cancel"].tap()

        // Settings
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        capture("08-settings")
        app.buttons["Done"].tap()

        // Dark mode
        XCUIDevice.shared.appearance = .dark
        // The switch is animated and nothing in the accessibility tree changes to wait on.
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(app.buttons["newTaskButton"].exists)
        capture("09-home-dark")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
