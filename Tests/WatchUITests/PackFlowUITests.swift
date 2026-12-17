import XCTest

/// Real taps through a day's packs, on the simulator, against the demo store: Monday with its run, the gym workout,
/// a calisthenics pack of the user's and a HIIT circuit (`-samplePacks YES`).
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

    /// All workouts starts any cardio unplanned; Pause, Resume, End and Discard leave nothing behind.
    func testAnUnplannedCardioSessionCanBeDiscarded() {
        let app = launch(screen: nil)
        pick(app, "Cardio", "Indoor Cycle")
        tap(app.buttons["Start"], "No ready screen")
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "The session didn't start")
        app.swipeRight()
        tap(app.buttons["Pause"], "No Pause")
        tap(app.buttons["Resume"], "Pause didn't turn into Resume")
        XCTAssertTrue(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 5), "Resume didn't go back")
        app.swipeRight()
        tap(app.buttons["End"], "No End on the controls")
        tap(app.buttons["Discard workout"], "End didn't ask")
        tap(app.buttons["Discard"], "Discard didn't ask again")
        XCTAssertTrue(app.buttons["All workouts"].waitForExistence(timeout: 5), "Today didn't come back")
    }

    /// The plan's run is the day's first session, and can be switched indoor before it starts.
    func testTheRunCanBeRunIndoors() {
        let app = launch(screen: nil)
        tap(app.buttons["Indoor"], "No Indoor switch")
        XCTAssertTrue(app.buttons["Indoor"].isSelected)
        tap(app.buttons["Start workout"], "No Start")
        XCTAssertTrue(app.staticTexts["countdown"].waitForExistence(timeout: 5), "The run didn't start")
    }

    /// A strength pack of the user's on the day is not a workout of its own: its exercises are in the day's list.
    func testAStrengthPackOnADayIsPartOfItsList() {
        let app = launch(screen: nil)
        scrolled(app, to: row(app, "Pull A"), "The day's workout isn't listed").tap()
        _ = scrolled(app, to: row(app, "Hanging Knee Raise"), "The pack's exercise isn't in the day's list")
        _ = scrolled(app, to: row(app, "HIIT 30/30"), "The circuit isn't listed")
        XCTAssertFalse(row(app, "Calisthenics").exists, "The pack stands beside the day's workout")
    }

    /// Started by itself from All workouts, the user's pack is logged set by set.
    func testAStrengthPackStartedFromAllWorkoutsIsLoggedSetBySet() {
        let app = launch(screen: nil)
        pick(app, "Calisthenics", "Calisthenics, ")
        tap(app.buttons["Start workout"], "No Start workout for the pack")
        tap(app.buttons["Log set"], "No set to log")
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 5), "No rest after the set")
    }

    /// Another day's weights are started without changing the day, and another day's run too.
    func testAnotherDaysWorkoutCanBeStarted() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "monday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        pick(app, "Weights", "Legs & Glutes")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'All of Monday'")).firstMatch
            .waitForExistence(timeout: 5), "Tuesday's weights didn't take Today")
        keepScreenshot("W-Other-day-list")
        tap(app.buttons["Start workout"], "No Start workout")
        XCTAssertTrue(app.buttons["Log set"].waitForExistence(timeout: 5) || app.buttons["Done"].exists,
                      "No exercise of the other day's list")

        app.terminate()
        app.launch()
        pick(app, "Runs & walks", "Tempo Run")
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 5), "No ready screen for the run")
    }

    /// A ready-made workout is logged like any list.
    func testAReadyWorkoutIsLoggedSetBySet() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "monday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        pick(app, "Push Pull Legs", "Push")
        keepScreenshot("W-Push-list")
        tap(app.buttons["Start workout"], "No Start workout for Push")
        tap(app.buttons["Done"], "No warmup to tick off")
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
        XCTAssertTrue(app.staticTexts["countdown"].waitForExistence(timeout: 5), "The run didn't start")

        app.swipeRight()
        keepScreenshot("W-Run-controls")
        tap(app.buttons["List"], "No List on the run's controls")
        let carryOn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue'")).firstMatch
        XCTAssertTrue(carryOn.waitForExistence(timeout: 5), "Today doesn't offer the run that's recording")
        keepScreenshot("W-Run-recording")
        carryOn.tap()
        XCTAssertTrue(app.staticTexts["countdown"].waitForExistence(timeout: 5), "Not back on the run")

        finishFromControls(app)
        XCTAssertTrue(header(app, "Calisthenics C").waitForExistence(timeout: 5), "The next session isn't up")
        XCTAssertTrue(app.buttons["Start workout"].exists, "The next session can't be started")
        XCTAssertFalse(app.buttons["Log set"].exists, "The next session started by itself")
        keepScreenshot("W-Next-session")
        // Core and skills are one workout: no list of them beside it.
        _ = scrolled(app, to: row(app, "Prone Superman"), "The day's core work isn't in its list")
        let run = scrolled(app, to: row(app, "Long Run"), "The run isn't listed")
        XCTAssertTrue(run.label.hasSuffix("done"), "The run isn't checked off")
        keepScreenshot("W-Session-done")
    }

    /// The complication only puts a run up: a tap on the watch face must not start recording one.
    func testTheComplicationDoesNotStartARun() {
        // `tap-start` hands the app what a tap on the complication does; a test can't open its link on a watch.
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "saturday", "-fresh", "YES", "-weeks", "0",
                               "-screen", "tap-start"]
        app.launch()
        XCTAssertFalse(app.staticTexts["pack-elapsed"].waitForExistence(timeout: 4), "The run started by itself")
        XCTAssertTrue(app.buttons["Start workout"].exists, "The run isn't up to be started")
    }

    /// The controls have a Voice button that mutes the voice for the workout under way. What it says when not
    /// muted depends on whether a line has found headphones, which the simulator has none of.
    func testTheVoiceCanBeMutedFromTheControls() {
        let app = launch()
        tap(row(app, "HIIT 30/30"), "The circuit isn't on Today")
        tap(app.buttons["Start workout"], "The circuit has no Start on Today")
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5), "The circuit didn't start")
        app.swipeRight()
        let voice = app.buttons["Voice"]
        XCTAssertTrue(voice.waitForExistence(timeout: 5), "No Voice button on the controls")
        keepScreenshot("W-Voice-controls")
        voice.tap()
        XCTAssertEqual(voice.value as? String, "Voice off", "The voice wasn't muted")
        voice.tap()
        XCTAssertNotEqual(voice.value as? String, "Voice off", "The voice wasn't given back")
    }

    /// The tempo run is a warm up, the run and a cool down, each with its time running down.
    func testTheTempoRunCountsDownEachPart() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "thursday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        tap(app.buttons["Start workout"], "No Start for the run")
        let says = { (text: String) in
            app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(says("Warm up"), "The run didn't start with its warm up")
        XCTAssertTrue(says("Then 15 min"), "The warm up doesn't say what comes")
        let clock = app.staticTexts["countdown"]
        XCTAssertTrue(clock.waitForExistence(timeout: 5), "No countdown")
        let before = clock.label
        sleep(3)
        XCTAssertLessThan(clock.label, before, "The time isn't running down")
        tap(app.buttons["Start run"], "The warm up can't be cut short")
        XCTAssertTrue(says("Run"), "No run")
        tap(app.buttons["Next"], "The run can't be ended by hand")
        XCTAssertTrue(says("Cool down"), "No cool down")
        tap(app.buttons["Next"], "The cool down can't be ended by hand")
        XCTAssertTrue(says("15 min done"), "Nothing says the run is done")
        finishFromControls(app)
    }

    /// The interval run says what to do: a warm up, then each 400 m with a walk after it.
    func testTheIntervalRunCuesEachRep() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-day", "tuesday", "-fresh", "YES", "-weeks", "0"]
        app.launch()
        tap(app.buttons["Start workout"], "No Start for the run")
        let says = { (text: String) in
            app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(says("Warm up"), "The run didn't start with its warm up")
        keepScreenshot("W-Run-warmup")
        tap(app.buttons["Start reps"], "The warm up can't be cut short")
        XCTAssertTrue(says("Run 1 of 6"), "No first rep")
        tap(app.buttons["Next"], "The rep can't be ended by hand")
        XCTAssertTrue(says("Walk"), "No walk after the rep")
        XCTAssertTrue(says("Next: run 2 of 6"), "The walk doesn't say what is next")
        tap(app.buttons["Next"], "The walk can't be cut short")
        XCTAssertTrue(says("Run 2 of 6"), "No second rep")
        finishFromControls(app)
    }

    /// Any session can be taken out of turn: finishing it puts up the one still to do.
    func testASessionTakenOutOfTurnIsFinishedOnItsOwn() {
        let app = launchSaturday()
        scrolled(app, to: row(app, "Calisthenics C"), "The day's workout isn't listed").tap()
        XCTAssertTrue(header(app, "Calisthenics C").waitForExistence(timeout: 5), "It didn't take the screen")
        scrolled(app, to: row(app, "Bird-Dog"), "No exercise to open").tap()
        tap(app.buttons["Log set"], "No set to log")
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 5), "No rest after the set")
        finishFromControls(app)

        XCTAssertTrue(header(app, "Long Run").waitForExistence(timeout: 5), "The run passed over didn't come back")
        let list = scrolled(app, to: row(app, "Calisthenics C"), "The finished workout isn't listed")
        XCTAssertTrue(list.label.hasSuffix("done"), "The finished workout isn't checked off")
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

    /// Scrolls Today down until `element` can be tapped. Slowly: a row swiped past is no longer in the list.
    private func scrolled(_ app: XCUIApplication, to element: XCUIElement, _ message: String) -> XCUIElement {
        for _ in 0..<20 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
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

    /// All workouts, then a kind, then a workout of that kind.
    private func pick(_ app: XCUIApplication, _ kind: String, _ name: String) {
        tap(app.buttons["All workouts"], "No All workouts")
        scrolled(app, to: row(app, "\(kind), "), "No \(kind)").tap()
        scrolled(app, to: row(app, name), "No \(name) under \(kind)").tap()
    }

    private func row(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func tap(_ element: XCUIElement, _ message: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), message)
        element.tap()
    }
}
