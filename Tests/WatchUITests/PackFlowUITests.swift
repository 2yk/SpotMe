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

    /// Plan 13's Saturday is three small packs: one can be taken out of turn, and finishing it checks it off and
    /// puts the next one still to do on Today.
    func testASmallPackIsFinishedOnItsOwn() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "saturday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 10), "No Today")
        XCTAssertTrue(header(app, "Skills").exists, "The first pack isn't up")

        scrolled(app, to: row(app, "Core C"), "Core C isn't listed").tap()
        XCTAssertTrue(header(app, "Core C").waitForExistence(timeout: 5), "Core C didn't take the screen")
        tap(app.buttons["Start workout"], "No Start workout for Core C")
        tap(app.buttons["Log set"], "No set to log")
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 5), "No rest after the set")
        app.swipeRight()
        tap(app.buttons["End"], "No End on the controls")
        tap(app.buttons["Finish"], "End didn't ask")
        tap(app.buttons["Save"], "No effort sheet")
        XCTAssertTrue(app.staticTexts["Session finished"].waitForExistence(timeout: 5), "No summary")
        app.swipeUp()
        app.swipeUp()
        tap(app.buttons["Done"], "No Done on the summary")

        XCTAssertTrue(header(app, "Skills").waitForExistence(timeout: 5), "The next pack to do isn't up")
        XCTAssertTrue(app.buttons["Start workout"].exists, "The next pack can't be started")
        keepScreenshot("W-Next-pack")
        let core = scrolled(app, to: row(app, "Core C"), "The finished pack isn't listed")
        XCTAssertTrue(core.label.hasSuffix("done"), "The finished pack isn't checked off")
        keepScreenshot("W-Pack-done")

        scrolled(app, to: row(app, "Grip"), "No Grip pack").tap()
        XCTAssertTrue(header(app, "Grip").waitForExistence(timeout: 5), "Grip didn't take the screen")
        _ = scrolled(app, to: row(app, "Farmer Carry"), "Grip doesn't show its exercise")
    }

    /// Kept in the test's results, for the Designer.
    private func keepScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Scrolls Today down until `element` can be tapped.
    private func scrolled(_ app: XCUIApplication, to element: XCUIElement, _ message: String) -> XCUIElement {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists, message)
        return element
    }

    /// Today's header: the day, the pack on show and the workout it belongs to, in one button.
    private func header(_ app: XCUIApplication, _ pack: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Saturday, \(pack)")).firstMatch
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
