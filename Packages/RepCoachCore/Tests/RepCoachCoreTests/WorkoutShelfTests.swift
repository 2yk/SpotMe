import XCTest
@testable import RepCoachCore

/// "All workouts": everything there is to start, whatever the day.
final class WorkoutShelfTests: XCTestCase {
    let plan = try! Plan.bundled()
    var gym: Plan { plan.withoutRuns() }
    var planned: PlanPacks { plan.planPacks() }

    func names(_ edits: PlanEdits = PlanEdits(), on day: String = "monday") -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: edits.shelves(plan: gym, planned: planned, on: day)
            .map { ($0.category.title, $0.packs.map(\.name)) })
    }

    func testEveryDaysWorkoutIsThereByKind() {
        let shelves = names()

        XCTAssertEqual(shelves["Weights"], ["Weights A", "Weights B", "Weights C"])
        XCTAssertEqual(shelves["Calisthenics"], ["Calisthenics A", "Calisthenics B", "Calisthenics C"])
        XCTAssertEqual(shelves["Recovery"], ["Active Recovery"])
        XCTAssertEqual(Array(shelves["Runs & walks", default: []].prefix(4)),
                       ["Interval Run", "Tempo Run", "Long Run", "Brisk Walk"])
        XCTAssertTrue(shelves["HIIT & core", default: []].contains("HIIT Circuit"))
        XCTAssertTrue(shelves["HIIT & core", default: []].contains("Core Circuit"))
        XCTAssertTrue(shelves["Cardio", default: []].contains("Elliptical"))
    }

    func testTheShelvesComeInOneOrder() {
        let order = PlanEdits().shelves(plan: gym, planned: planned, on: "monday").map(\.category)

        XCTAssertEqual(order, [.weights, .calisthenics, .runs, .circuits, .cardio, .recovery])
    }

    func testTheDaysOwnKeepTheirIdsAndOthersHaveTheirOwn() throws {
        let shelves = PlanEdits().shelves(plan: gym, planned: planned, on: "thursday")
        let all = shelves.flatMap(\.packs)

        XCTAssertEqual(all.first { $0.name == "Calisthenics B" }?.id, Pack.mainId)
        XCTAssertEqual(all.first { $0.name == "Tempo Run" }?.id, Pack.runId)
        XCTAssertEqual(all.first { $0.name == "Weights B" }?.id, "day.tuesday")
        XCTAssertEqual(all.first { $0.name == "Long Run" }?.id, "run.saturday")
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "An id twice")
        XCTAssertNotNil(all.first { $0.name == "Long Run" }?.runReps, "Another day's run keeps its parts")
    }

    func testAnotherDaysListIsFoundByItsId() throws {
        let list = try XCTUnwrap(PlanEdits().planList("day.tuesday", plan: gym, planned: planned))

        XCTAssertEqual(list.name, "Weights B")
        XCTAssertEqual(list.kind, .strength)
        XCTAssertFalse(try XCTUnwrap(list.items).contains { $0.isRun }, "The run is its own workout")
        XCTAssertNil(PlanEdits().planList("plan-hiit-circuit", plan: gym, planned: planned))
    }

    func testTheUsersOwnPacksSitWithTheirKind() {
        var edits = PlanEdits()
        edits.packs["pack-elliptical"] = Pack(id: "pack-elliptical", name: "Elliptical 20", kind: .cardio,
                                              activity: .elliptical, goalMinutes: 20)
        edits.packs["pack-pull"] = Pack(id: "pack-pull", name: "Calisthenics Pull", kind: .strength, items: [])

        XCTAssertEqual(names(edits)["Cardio"]?.contains("Elliptical 20"), true)
        XCTAssertEqual(names(edits)["Calisthenics"]?.last, "Calisthenics Pull")
    }
}
