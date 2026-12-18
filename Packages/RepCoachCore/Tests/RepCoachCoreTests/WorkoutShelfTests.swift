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

    // MARK: Packs on the iPhone: remove, update, move

    func entries(_ edits: PlanEdits, on day: String = "monday") -> [WorkoutShelf.Entry] {
        edits.shelves(plan: gym, planned: planned, on: day).flatMap(\.entries)
    }

    func testAPlanWorkoutTakenOutIsPutAwayAndCanBePutBack() throws {
        var edits = PlanEdits()
        let run = try XCTUnwrap(entries(edits).first { $0.libraryId == "run.thursday" })

        edits.removeWorkout(run)

        XCTAssertFalse(entries(edits).contains { $0.libraryId == "run.thursday" })
        XCTAssertEqual(edits.removedWorkouts(plan: gym, planned: planned).map(\.libraryId), ["run.thursday"])
        XCTAssertFalse(edits.isEmpty)
        // The plan's day still has it.
        XCTAssertNotNil(planned.runs["thursday"])

        edits.restoreWorkout("run.thursday")

        XCTAssertTrue(entries(edits).contains { $0.libraryId == "run.thursday" })
        XCTAssertTrue(edits.isEmpty)
    }

    func testAReadyWorkoutAndAQuickStartCanBeTakenOutToo() throws {
        var edits = PlanEdits()
        for id in ["ready-push", "quick-elliptical", "starter-hiit"] {
            edits.removeWorkout(try XCTUnwrap(entries(edits).first { $0.libraryId == id }))
        }
        let left = entries(edits).map(\.libraryId)

        XCTAssertFalse(left.contains("ready-push"))
        XCTAssertFalse(left.contains("quick-elliptical"))
        XCTAssertFalse(left.contains("starter-hiit"))
        XCTAssertTrue(left.contains("ready-pull"))
    }

    func testOneOfTheUsersOwnIsDeletedAndComesOffItsDays() throws {
        var edits = PlanEdits()
        edits.packs["pack-pull"] = Pack(id: "pack-pull", name: "My Pull", kind: .strength, items: [])
        edits.addPack("pack-pull", to: "tuesday", planned: planned)
        let own = try XCTUnwrap(entries(edits).first { $0.libraryId == "pack-pull" })

        XCTAssertFalse(own.isBuiltIn)
        edits.removeWorkout(own)

        XCTAssertNil(edits.packs["pack-pull"])
        XCTAssertFalse(entries(edits).contains { $0.libraryId == "pack-pull" })
        XCTAssertFalse(edits.packIds(on: "tuesday", planned: planned).contains("pack-pull"))
        XCTAssertTrue(edits.hidden.isEmpty)
    }

    func testAnEditedPlanWorkoutKeepsItsPlaceEvenRenamedAndRevertsToTheOriginal() throws {
        var edits = PlanEdits()
        let day = try XCTUnwrap(planned.days.first { planned.runs[$0] != nil && $0 != "monday" })
        let original = try XCTUnwrap(entries(edits).first { $0.libraryId == "run.\(day)" })
        var copy = original.pack
        copy.id = ""
        copy.name = "My long run"
        copy.basedOn = original.libraryId
        let id = edits.savePack(copy, on: day, planned: planned)

        let edited = try XCTUnwrap(entries(edits).first { $0.libraryId == "run.\(day)" })
        XCTAssertEqual(edited.pack.id, id)
        XCTAssertEqual(edited.pack.name, "My long run")
        XCTAssertEqual(edited.replaces?.name, original.pack.name)
        XCTAssertTrue(edited.isBuiltIn)
        XCTAssertEqual(entries(edits).filter { $0.pack.name == "My long run" }.count, 1)
        XCTAssertTrue(edits.packIds(on: day, planned: planned).contains(id))

        edits.revertWorkout(edited, planned: planned)

        XCTAssertNil(edits.packs[id])
        XCTAssertEqual(entries(edits).first { $0.libraryId == "run.\(day)" }?.pack.name, original.pack.name)
        XCTAssertEqual(edits.packIds(on: day, planned: planned), planned.ids(on: day))
    }

    func testRemovingAnEditedPlanWorkoutKeepsTheUsersVersionOnItsDays() throws {
        var edits = PlanEdits()
        let day = try XCTUnwrap(planned.days.first { planned.runs[$0] != nil })
        let original = try XCTUnwrap(entries(edits).first { $0.libraryId == "run.\(day)" })
        var copy = original.pack
        copy.id = ""
        copy.basedOn = original.libraryId
        let id = edits.savePack(copy, on: day, planned: planned)
        let edited = try XCTUnwrap(entries(edits).first { $0.libraryId == "run.\(day)" })

        edits.removeWorkout(edited)

        XCTAssertFalse(entries(edits).contains { $0.libraryId == "run.\(day)" })
        XCTAssertNotNil(edits.packs[id])
        XCTAssertTrue(edits.packIds(on: day, planned: planned).contains(id))
    }

    func testAWorkoutCanBeMovedToAnotherCategory() throws {
        var edits = PlanEdits()
        edits.packs["pack-legs"] = Pack(id: "pack-legs", name: "Leg day", kind: .strength, items: [],
                                        category: .splits)

        XCTAssertEqual(names(edits)["Push Pull Legs"]?.last, "Leg day")
        XCTAssertNil(names(edits)["Weights"]?.first { $0 == "Leg day" })

        // A ready-made one the user edited can leave its shelf for another.
        var push = try XCTUnwrap(entries(PlanEdits()).first { $0.libraryId == "ready-push" }).pack
        push.id = "pack-push"
        push.basedOn = "ready-push"
        push.category = .fullBody
        edits.packs[push.id] = push

        XCTAssertEqual(names(edits)["Full body"]?.contains("Push"), true)
        XCTAssertEqual(names(edits)["Push Pull Legs"], ["Pull", "Legs", "Leg day"])
    }

    func testTheUsersVersionOfAQuickStartOrAStarterTakesItsPlace() throws {
        var edits = PlanEdits()
        for libraryId in ["quick-elliptical", "starter-core"] {
            var copy = try XCTUnwrap(entries(edits).first { $0.libraryId == libraryId }).pack
            copy.id = ""
            copy.name = "Mine \(libraryId)"
            copy.basedOn = libraryId
            let id = edits.savePack(copy, planned: planned)
            edits.addPack(id, to: "tuesday", planned: planned)

            let all = entries(edits)
            let edited = try XCTUnwrap(all.first { $0.libraryId == libraryId })
            XCTAssertEqual(edited.pack.id, id)
            XCTAssertNotNil(edited.replaces)
            XCTAssertEqual(all.filter { $0.pack.id == id }.count, 1, "The version is listed once")

            edits.revertWorkout(edited, planned: planned)

            XCTAssertNil(edits.packs[id])
            XCTAssertNil(entries(edits).first { $0.libraryId == libraryId }?.replaces)
            // Neither can be on a day, so the version just comes off it.
            XCTAssertNil(edits.dayPacks["tuesday"], "Nothing left over on the day")
        }
    }

    func testAPackOfHisOwnNamedLikeAQuickStartOrADaysListIsHis() throws {
        var edits = PlanEdits()
        edits.packs["pack-elliptical"] = Pack(id: "pack-elliptical", name: "Elliptical", kind: .cardio,
                                              activity: .elliptical, goalMinutes: 20)
        edits.packs["pack-legs"] = Pack(id: "pack-legs", name: "Legs & Glutes", kind: .strength, items: [])

        for day in ["monday", "tuesday"] {
            let all = entries(edits, on: day)
            XCTAssertEqual(all.first { $0.libraryId == "pack-elliptical" }?.isBuiltIn, false)
            XCTAssertNil(all.first { $0.libraryId == "quick-elliptical" }?.replaces)
            XCTAssertEqual(all.first { $0.libraryId == "pack-legs" }?.isBuiltIn, false, day)
            XCTAssertNil(all.first { $0.libraryId == "day.tuesday" }?.replaces, day)
        }
    }

    func testAMoveHardOnTheLowerBackLeavesTheReadyOnesWhenThePlanDropsIt() throws {
        let database = try XCTUnwrap(ExerciseDatabase.shared)
        let day = try XCTUnwrap(gym.days.first { $0.items.contains { $0.exerciseId == "hack-squat" } })
        XCTAssertGreaterThan(database.exercise(id: "hack-squat")?.injury["lowerBack"] ?? 0, 1)
        var edits = PlanEdits()
        edits.remove("hack-squat", from: day)

        let ids = ReadyWorkout.all(plan: edits.applied(to: gym)).flatMap { $0.pack.items ?? [] }.map(\.exerciseId)

        XCTAssertFalse(ids.contains("hack-squat"))
    }

    func testEditsWithoutRemovedWorkoutsStillDecode() throws {
        let old = #"{"days":{},"custom":{},"schedule":{},"packs":{},"dayPacks":{}}"#
        let edits = try JSONDecoder().decode(PlanEdits.self, from: Data(old.utf8))
        XCTAssertTrue(edits.hidden.isEmpty)

        var removed = PlanEdits(hidden: ["ready-core"])
        removed.packs["pack-x"] = Pack(id: "pack-x", name: "X", kind: .strength, items: [], category: .recovery)
        let back = try JSONDecoder().decode(PlanEdits.self, from: JSONEncoder().encode(removed))
        XCTAssertEqual(back, removed)
        XCTAssertEqual(back.packs["pack-x"]?.category, .recovery)
    }

    // MARK: Motions

    /// Every exercise of every workout in the library, and every move of every circuit, has a figure to show.
    func testEveryExerciseOfEveryWorkoutHasItsMotion() throws {
        let library = try XCTUnwrap(FigureLibrary.shared)
        var missing: [String] = []
        for entry in entries(PlanEdits()) {
            let pack = entry.pack
            for item in pack.items ?? [] where item.kind != .checklist && item.kind != .percentOfMax {
                if library.figure(forExercise: item.exerciseId) == nil { missing.append("\(pack.name): \(item.name)") }
            }
            for move in pack.intervals?.moves ?? [] {
                if move.exerciseId.flatMap({ library.figure(forExercise: $0) }) == nil {
                    missing.append("\(pack.name): \(move.name)")
                }
            }
        }
        XCTAssertEqual(missing, [])
    }
}
