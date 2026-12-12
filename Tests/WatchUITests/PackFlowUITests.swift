import XCTest

/// Real taps through a day's packs, on the simulator, against the demo store: Monday with its run, the gym workout,
/// a calisthenics list and a HIIT circuit (`-samplePacks YES`).
final class PackFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A circuit takes Today's button when tapped, runs, is finished from its controls, asks for an effort, sums up
    /// and is checked.
    func testACircuitRunsFromTodayToItsSummary() {
        let app = launch()
        tap(row(app, "HIIT 30/30"), "The circuit isn't on Today")
        tap(app.buttons["Start workout"], "The circuit has no Start on Today")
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
        // This screen argument puts Today back at its end, where the circuit now is.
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

    /// The plan's run is the day's first session, and can be switched indoor before it starts.
    func testTheRunCanBeRunIndoors() {
        let app = launch(screen: nil)
        tap(app.buttons["Indoor"], "No Indoor switch")
        XCTAssertTrue(app.buttons["Indoor"].isSelected)
        tap(app.buttons["Start workout"], "No Start")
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

    /// Plan 13's Saturday: the run is the first session and has Today's button. It can be left for the list and
    /// returned to while it records, and finishing it puts the next session up, to be started by hand.
    func testTheRunIsASessionAndTheNextOneFollows() {
        let app = launchSaturday()
        XCTAssertTrue(header(app, "Long Run").exists, "The run isn't the day's first session")
        keepScreenshot("W-Run-up")
        app.buttons["Start workout"].tap()
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "The run didn't start")

        app.swipeRight()
        keepScreenshot("W-Run-controls")
        tap(app.buttons["List"], "No List on the run's controls")
        let carryOn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue'")).firstMatch
        XCTAssertTrue(carryOn.waitForExistence(timeout: 5), "Today doesn't offer the run that's recording")
        keepScreenshot("W-Run-recording")
        carryOn.tap()
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "Not back on the run")

        finishFromControls(app)
        XCTAssertTrue(header(app, "Skills").waitForExistence(timeout: 5), "The next session isn't up")
        XCTAssertTrue(app.buttons["Start workout"].exists, "The next session can't be started")
        XCTAssertFalse(app.buttons["Log set"].exists, "The next session started by itself")
        keepScreenshot("W-Next-session")
        let run = scrolled(app, to: row(app, "Long Run"), "The run isn't listed")
        XCTAssertTrue(run.label.hasSuffix("done"), "The run isn't checked off")
        keepScreenshot("W-Session-done")
    }

    /// Any session can be taken out of turn: finishing it puts up the one after it in the day.
    func testASessionTakenOutOfTurnIsFinishedOnItsOwn() {
        let app = launchSaturday()
        scrolled(app, to: row(app, "Core C"), "Core C isn't listed").tap()
        XCTAssertTrue(header(app, "Core C").waitForExistence(timeout: 5), "Core C didn't take the screen")
        tap(app.buttons["Start workout"], "No Start workout for Core C")
        tap(app.buttons["Log set"], "No set to log")
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 5), "No rest after the set")
        finishFromControls(app)

        XCTAssertTrue(header(app, "Grip").waitForExistence(timeout: 5), "The session after Core C isn't up")
        _ = scrolled(app, to: row(app, "Farmer Carry"), "Grip doesn't show its exercise")
        let core = scrolled(app, to: row(app, "Core C"), "The finished session isn't listed")
        XCTAssertTrue(core.label.hasSuffix("done"), "The finished session isn't checked off")
        XCTAssertFalse(row(app, "Long Run").label.hasSuffix("done"), "The run passed over was checked off")

        scrolled(app, to: row(app, "Skills"), "No Skills").tap()
        XCTAssertTrue(header(app, "Skills").waitForExistence(timeout: 5), "Skills didn't take the screen")
    }

    private func launchSaturday() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "saturday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 10), "No Today")
        return app
    }

    /// Swipe to the controls, End, Finish, the effort, the summary's Done.
    private func finishFromControls(_ app: XCUIApplication) {
        app.swipeRight()
        tap(app.buttons["End"], "No End on the controls")
        tap(app.buttons["Finish"], "End didn't ask")
        tap(app.buttons["Save"], "No effort sheet")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label IN {'Session finished', 'Saved to Health'}"))
            .firstMatch.waitForExistence(timeout: 5), "No summary")
        app.swipeUp()
        app.swipeUp()
        tap(app.buttons["Done"], "No Done on the summary")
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
