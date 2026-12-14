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
        XCTAssertNil(plan.planPacks().runs["thursday"]?.runIntervals)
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
