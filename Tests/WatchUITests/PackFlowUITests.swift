import XCTest

/// Real taps through a day's packs, on the simulator, against the demo store: Monday with its run, the gym workout,
/// a calisthenics list and a HIIT circuit (`-samplePacks YES`).
final class PackFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A circuit opens from Today, runs, is finished from its controls, asks for an effort, sums up and is checked.
    func testACircuitRunsFromTodayToItsSummary() {
        let app = launch()
        tap(row(app, "HIIT 30/30"), "The circuit isn't on Today")
        tap(app.buttons["Start"], "No ready screen")
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5), "The circuit didn't start")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.staticTexts["Bodyweight Squat"].waitForExistence(timeout: 5), "No first move")
        app.swipeRight()
        tap(app.buttons["End"], "No End on the controls")
        tap(app.buttons["Finish"], "End didn't ask")
        tap(app.buttons["Save"], "No effort sheet")
        XCTAssertTrue(app.staticTexts["Session finished"].waitForExistence(timeout: 5), "No summary")
        app.swipeUp()
        app.swipeUp()
        tap(app.buttons["Done"], "No Done on the summary")
        XCTAssertTrue(row(app, "HIIT 30/30").waitForExistence(timeout: 5), "Today didn't come back")
        XCTAssertTrue(row(app, "HIIT 30/30").label.hasSuffix("done"), "The circuit isn't checked off")
    }

    /// Other workout starts any cardio unplanned; Pause, Resume, End and Discard leave nothing behind.
    func testAnUnplannedCardioSessionCanBeDiscarded() {
        let app = launch()
        tap(app.buttons["Other workout"], "No Other workout")
        tap(row(app, "Indoor Cycle"), "No Indoor Cycle to pick")
        tap(app.buttons["Start"], "No ready screen")
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "The session didn't start")
        app.swipeRight()
        tap(app.buttons["Pause"], "No Pause")
        tap(app.buttons["Resume"], "Pause didn't turn into Resume")
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "Resume didn't go back")
        app.swipeRight()
        tap(app.buttons["End"], "No End on the controls")
        tap(app.buttons["Discard"], "End didn't ask")
        XCTAssertTrue(app.buttons["Other workout"].waitForExistence(timeout: 5), "Today didn't come back")
    }

    /// The plan's run can be switched indoor before it starts.
    func testTheRunCanBeRunIndoors() {
        let app = launch(screen: nil)
        tap(row(app, "Recovery Run"), "The run isn't on Today")
        tap(app.buttons["Indoor"], "No Indoor switch")
        XCTAssertTrue(app.buttons["Indoor"].isSelected)
        tap(app.buttons["Start"], "No Start")
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "The run didn't start")
    }

    /// A strength list of the user's takes the day's place and is logged set by set.
    func testAStrengthListIsLoggedSetBySet() {
        let app = launch()
        tap(row(app, "Calisthenics"), "The list isn't on Today")
        tap(app.buttons["Start workout"], "No Start workout for the list")
        tap(app.buttons["Log set"], "No set to log")
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 5), "No rest after the set")
    }

    /// While a list's workout records there is no way off it, to the gym workout or another day.
    func testARecordingListCannotBeLeft() {
        let app = launch(screen: "own-running")
        let back = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'All of Monday'")).firstMatch
        tap(back, "No way back shown")
        XCTAssertTrue(app.staticTexts["Finish Calisthenics first"].waitForExistence(timeout: 5),
                      "Leaving a recording list wasn't stopped")
    }

    /// - Parameter screen: `packs-end` opens Today scrolled to the packs after the gym workout.
    private func launch(screen: String? = "packs-end") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-plan", "12", "-day", "monday", "-fresh", "YES", "-samplePacks", "YES"]
        if let screen { app.launchArguments += ["-screen", screen] }
        app.launch()
        return app
    }

    private func row(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func tap(_ element: XCUIElement, _ message: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), message)
        element.tap()
    }
}
