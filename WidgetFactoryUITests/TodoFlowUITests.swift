import XCTest

/// End-to-end checks of the main flows, driven through the real UI on an empty in-memory store.
@MainActor
final class TodoFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-skipSplash"]
        app.launch()
    }

    func testAddingATaskFromHomeShowsItInTasks() {
        addTaskFromHome(titled: "Buy oat milk")

        app.buttons["smartList-all"].tap()
        XCTAssertTrue(app.staticTexts["Buy oat milk"].waitForExistence(timeout: 5))
    }

    func testCompletingATaskMovesItToCompleted() {
        addTaskFromHome(titled: "Send invoice")
        app.buttons["smartList-all"].tap()

        let check = app.buttons["check-Send invoice"]
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        XCTAssertEqual(check.label, "Mark “Send invoice” as done")
        check.tap()

        XCTAssertTrue(app.staticTexts["Completed"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["check-Send invoice"].label, "Mark “Send invoice” as not done")
    }

    func testQuickAddInDoTodayCountsTowardsToday() {
        app.buttons["smartList-today"].tap()

        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Stretch\n")
        XCTAssertTrue(app.staticTexts["Stretch"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["1 task left"].waitForExistence(timeout: 5))
    }

    func testCreatingAListAndAddingATaskToIt() {
        app.buttons["newListButton"].tap()
        let name = app.textFields["listNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Groceries")
        app.buttons["saveListButton"].tap()

        let row = app.buttons["Groceries, 0 open"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Tomatoes\n")
        XCTAssertTrue(app.staticTexts["Tomatoes"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Groceries, 1 open"].waitForExistence(timeout: 5))
    }

    func testSaveIsDisabledUntilTheTaskHasATitle() {
        app.buttons["newTaskButton"].tap()
        let save = app.buttons["saveTaskButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)

        app.textFields["taskTitleField"].typeText("x")
        XCTAssertTrue(save.isEnabled)
    }

    func testDeepLinksOpenTheirDestinations() {
        XCTAssertTrue(app.buttons["newTaskButton"].waitForExistence(timeout: 5))

        XCUIDevice.shared.system.open(URL(string: "widgetfactory://list/smart/starred")!)
        XCTAssertTrue(app.navigationBars["Starred"].waitForExistence(timeout: 10))

        XCUIDevice.shared.system.open(URL(string: "widgetfactory://new")!)
        XCTAssertTrue(app.textFields["taskTitleField"].waitForExistence(timeout: 10))
        app.buttons["Cancel"].tap()

        // A link to a task that does not exist, and version 1's link format, open nothing: no
        // editor, and no "No Longer Here" sheet either.
        XCUIDevice.shared.system.open(URL(string: "widgetfactory://item/6F9619FF-8B86-D011-B42D-00C04FC964FF")!)
        XCUIDevice.shared.system.open(URL(string: "widgetfactory://todo/3")!)
        XCTAssertFalse(app.staticTexts["No Longer Here"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["taskTitleField"].exists)
        XCTAssertTrue(app.navigationBars["Starred"].isHittable, "The list should still be in front, with nothing over it.")
    }

    // MARK: - Helpers

    private func addTaskFromHome(titled title: String) {
        app.buttons["newTaskButton"].tap()
        let field = app.textFields["taskTitleField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText(title)
        app.buttons["saveTaskButton"].tap()
        XCTAssertTrue(app.buttons["newTaskButton"].waitForExistence(timeout: 5))
    }
}
