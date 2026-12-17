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

        XCTAssertEqual(shelves["Weights"], ["Upper Strength + Arms", "Legs & Glutes", "Upper Muscle + Arms"])
        XCTAssertEqual(shelves["Push Pull Legs"], ["Push", "Pull", "Legs"])
        XCTAssertEqual(shelves["By muscle"],
                       ["Chest", "Back", "Shoulders", "Arms", "Glutes & Hamstrings", "Core"])
        XCTAssertEqual(shelves["Full body"], ["Full Body", "Upper Body", "Dumbbells Only"])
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

        XCTAssertEqual(order, [.weights, .splits, .muscles, .fullBody, .calisthenics, .runs, .circuits, .cardio,
                               .recovery])
    }

    func testTheDaysOwnKeepTheirIdsAndOthersHaveTheirOwn() throws {
        let shelves = PlanEdits().shelves(plan: gym, planned: planned, on: "thursday")
        let all = shelves.flatMap(\.packs)

        XCTAssertEqual(all.first { $0.name == "Calisthenics B" }?.id, Pack.mainId)
        XCTAssertEqual(all.first { $0.name == "Tempo Run" }?.id, Pack.runId)
        XCTAssertEqual(all.first { $0.name == "Legs & Glutes" }?.id, "day.tuesday")
        XCTAssertEqual(all.first { $0.name == "Legs & Glutes" }?.note, "Weights B")
        XCTAssertEqual(all.first { $0.name == "Push" }?.id, "ready-push")
        XCTAssertEqual(all.first { $0.name == "Long Run" }?.id, "run.saturday")
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "An id twice")
        XCTAssertNotNil(all.first { $0.name == "Long Run" }?.runReps, "Another day's run keeps its parts")
    }

    func testAnotherDaysListIsFoundByItsId() throws {
        let list = try XCTUnwrap(PlanEdits().namedList("day.tuesday", plan: gym, planned: planned))

        XCTAssertEqual(list.name, "Legs & Glutes")
        XCTAssertEqual(list.kind, .strength)
        XCTAssertFalse(try XCTUnwrap(list.items).contains { $0.isRun }, "The run is its own workout")
        XCTAssertEqual(PlanEdits().namedList("ready-chest", plan: gym, planned: planned)?.name, "Chest")
        XCTAssertNil(PlanEdits().namedList("plan-hiit-circuit", plan: gym, planned: planned))
    }

    func testEveryReadyWorkoutHasAllItsExercisesReadyToLog() throws {
        let database = try XCTUnwrap(ExerciseDatabase.shared)
        let planIds = Set(plan.days.flatMap(\.items).map(\.exerciseId))
        let workouts = ReadyWorkout.all(plan: gym)
        XCTAssertEqual(workouts.count, 12)
        for workout in workouts {
            let items = try XCTUnwrap(workout.pack.items)
            let moves = items.filter { $0.kind != .checklist }
            XCTAssertEqual(items.count, moves.count + 2, "A warmup and a stretch round \(workout.pack.name)")
            XCTAssertGreaterThanOrEqual(moves.count, 6, "A move is missing from \(workout.pack.name)")
            XCTAssertEqual(Set(items.map(\.exerciseId)).count, items.count, "A move twice in \(workout.pack.name)")
            for move in moves {
                XCTAssertNil(move.supersetGroup, move.name)
                XCTAssertNotNil(move.sets, move.name)
                XCTAssertNotNil(move.restSec, move.name)
                if move.kind == .timed { XCTAssertNotNil(move.secMax, move.name) }
                if move.kind == .reps { XCTAssertNotNil(move.repMax, move.name) }
                if move.kind == .weighted {
                    XCTAssertNotNil(move.repMax, move.name)
                    XCTAssertNotNil(move.increment, move.name)
                    XCTAssertEqual(move.sessionsAtTopToProgress, 1, move.name)
                }
                // Safe for the lower back, or one the plan already has him do.
                if !planIds.contains(move.exerciseId) {
                    let exercise = try XCTUnwrap(database.exercise(id: move.exerciseId), move.name)
                    XCTAssertLessThanOrEqual(exercise.injury["lowerBack"] ?? 0, 1, exercise.name)
                }
            }
        }
    }

    func testAReadyWorkoutTakesThePlansSetsAndReps() throws {
        let push = try XCTUnwrap(ReadyWorkout.all(plan: gym).first { $0.pack.id == "ready-push" })
        let bench = try XCTUnwrap(push.pack.items?.first { $0.exerciseId == "barbell-bench-press" })

        XCTAssertEqual(bench.sets, 4)
        XCTAssertEqual(bench.repMin, 5)
        XCTAssertEqual(bench.repMax, 8)
    }

    func testTheUsersCopyOfAReadyOneTakesItsPlace() {
        var edits = PlanEdits()
        edits.packs["pack-push"] = Pack(id: "pack-push", name: "Push", kind: .strength, items: [])

        let push = edits.shelves(plan: gym, planned: planned, on: "monday").first { $0.category == .splits }

        XCTAssertEqual(push?.packs.map(\.id), ["pack-push", "ready-pull", "ready-legs"])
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
