import XCTest
@testable import RepCoachCore

/// The interval run: warm up, 6 × 400 m at 10 km/h with a 90 s walk between, cool down.
final class RunIntervalsTests: XCTestCase {
    let plan = try! Plan.bundled()

    func tuesdaysRun() throws -> Pack { try XCTUnwrap(plan.planPacks().runs["tuesday"]) }

    func testThePlansRunCarriesItsReps() throws {
        let run = try tuesdaysRun()
        let reps = try XCTUnwrap(run.runReps)
        XCTAssertEqual(reps, RunIntervals(warmupSec: 600, reps: 6, repMeters: 400, kmh: 10, walkSec: 90,
                                          cooldownSec: 300))
        XCTAssertEqual(run.summary, "6 × 400 m")
        XCTAssertEqual(reps.paceSecPerKm, 360)
        XCTAssertEqual(reps.repSeconds, 144)
        XCTAssertNil(plan.planPacks().runs["sunday"]?.runIntervals, "A walk is one stretch with no parts")
    }

    func testOutdoorsARepIsADistance() throws {
        let parts = try XCTUnwrap(try tuesdaysRun().runIntervals).parts(indoors: false)

        XCTAssertEqual(parts.map(\.kind), [.warmUp, .run, .walk, .run, .walk, .run, .walk, .run, .walk, .run, .walk,
                                           .run, .coolDown], "A walk between reps, none after the last")
        XCTAssertEqual(parts.first, RunPart(kind: .warmUp, seconds: 600))
        XCTAssertEqual(parts[1], RunPart(kind: .run, rep: 1, meters: 400))
        XCTAssertEqual(parts[2], RunPart(kind: .walk, rep: 1, seconds: 90))
        XCTAssertEqual(parts[11], RunPart(kind: .run, rep: 6, meters: 400))
        XCTAssertEqual(parts.last, RunPart(kind: .coolDown, seconds: 300))
    }

    func testIndoorsARepIsTimedAtTheTargetSpeed() throws {
        let parts = try XCTUnwrap(try tuesdaysRun().runIntervals).parts(indoors: true)

        XCTAssertEqual(parts[1], RunPart(kind: .run, rep: 1, seconds: 144))
    }

    func testTheTempoRunIsTimedInItsThreeParts() throws {
        let run = try XCTUnwrap(plan.planPacks().runs["thursday"])
        let reps = try XCTUnwrap(run.runReps)

        XCTAssertEqual(reps.parts(indoors: false), [RunPart(kind: .warmUp, seconds: 600),
                                                    RunPart(kind: .run, rep: 1, seconds: 900),
                                                    RunPart(kind: .coolDown, seconds: 300)])
        XCTAssertEqual(reps.parts(indoors: true), reps.parts(indoors: false), "Time is time on a treadmill too")
        XCTAssertEqual(reps.title, "15 min")
        XCTAssertEqual(run.summary, "30 min", "The whole run is still what the list says")
    }

    func testTheLongRunsMiddleIsADistanceWithNoSpeed() throws {
        let run = try XCTUnwrap(plan.planPacks().runs["saturday"])
        let reps = try XCTUnwrap(run.runReps)

        for indoors in [false, true] {
            XCTAssertEqual(reps.parts(indoors: indoors)[1], RunPart(kind: .run, rep: 1, meters: 5000))
        }
        XCTAssertNil(reps.repSeconds)
        XCTAssertEqual(reps.title, "5 km")
        XCTAssertEqual(reps.target, "HR 132–143")
        XCTAssertEqual(run.summary, "5 km")
    }

    func testEachSwitchIsAnnouncedBeforeItComes() {
        let run = RunPart(kind: .run, rep: 1, seconds: 900)
        XCTAssertEqual(VoiceCues.warning(before: run).map(\.words), ["Ten seconds.", "Get ready."])
        XCTAssertEqual(VoiceCues.warning(before: RunPart(kind: .coolDown, seconds: 300)).map(\.words),
                       ["Ten seconds."])
        XCTAssertEqual(VoiceCues.warning(before: nil).map(\.words), ["Ten seconds."], "The end of the run")
        XCTAssertEqual(VoiceCues.start(run, of: 1).words, "Go.", "One stretch has no number")
    }

    func testARunSwitchedToSomethingElseHasNoReps() throws {
        var run = try tuesdaysRun()
        run.activity = .indoorCycle
        XCTAssertNil(run.runReps)
        XCTAssertEqual(run.summary, "Time and heart rate")
    }

    func testAChangedRunKeepsItsReps() throws {
        var run = try tuesdaysRun()
        run.name = "Track night"
        let stored = try JSONDecoder().decode(Pack.self, from: JSONEncoder().encode(run))
        XCTAssertEqual(stored.runIntervals, run.runIntervals)
    }
}
