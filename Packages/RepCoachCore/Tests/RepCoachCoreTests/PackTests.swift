import XCTest
import SwiftData
@testable import RepCoachCore

/// The store as build 13 left it on the owner's devices: no pack fields on a session.
enum StoreBuild13 {
    @Model
    final class WorkoutSession {
        @Attribute(.unique) var id: UUID
        var date: Date
        var dayKey: String
        var isDeload: Bool
        var healthKitWorkoutId: UUID?
        var endedAt: Date?
        var effort: Int?
        var activeSeconds: Double?
        var energyKcal: Double?
        var averageHeartRate: Double?
        var savedWorkoutIdList: String?
        @Relationship(deleteRule: .cascade, inverse: \ExerciseLog.session)
        var logs: [ExerciseLog] = []

        init(id: UUID, date: Date, dayKey: String) {
            self.id = id
            self.date = date
            self.dayKey = dayKey
            self.isDeload = false
        }
    }

    @Model
    final class ExerciseLog {
        var session: WorkoutSession?
        var exerciseId: String
        var order: Int
        var completedAt: Date?
        var skipped: Bool = false
        var slotExerciseId: String?
        @Relationship(deleteRule: .cascade, inverse: \SetLog.log)
        var sets: [SetLog] = []

        init(exerciseId: String, order: Int) {
            self.exerciseId = exerciseId
            self.order = order
        }
    }

    @Model
    final class SetLog {
        var log: ExerciseLog?
        var index: Int
        var weight: Double
        var reps: Int
        var seconds: Int?
        var timestamp: Date
        var isRampUp: Bool = false

        init(index: Int, weight: Double, reps: Int) {
            self.index = index
            self.weight = weight
            self.reps = reps
            self.timestamp = .now
        }
    }
}

final class PackTests: StoreTestCase {
    private var shipped: Plan!
    private var planPacks: PlanPacks!

    override func setUpWithError() throws {
        try super.setUpWithError()
        shipped = try Plan.previous()
        planPacks = shipped.planPacks()
    }

    private func day(_ key: String) throws -> PlanDay {
        try XCTUnwrap(shipped.withoutRuns().days.first { $0.key == key })
    }

    private let calisthenics = Pack(id: "pack-calisthenics", name: "Calisthenics", kind: .strength, items: [
        PlanItem(name: "Push-Up", exerciseId: "push-up", group: "Calisthenics", kind: .reps, sets: 3,
                 repMin: 10, repMax: 15, restSec: 60),
    ])

    // MARK: The plan's runs

    func testThePlansRunsBecomeOutdoorRunPacks() {
        XCTAssertEqual(Set(planPacks.runs.keys), ["monday", "tuesday", "thursday", "saturday"])
        XCTAssertEqual(planPacks.runs["monday"]?.name, "Recovery Run")
        XCTAssertEqual(planPacks.runs["monday"]?.activity, .outdoorRun)
        XCTAssertEqual(planPacks.runs["monday"]?.goalMinutes, 30)
        XCTAssertEqual(planPacks.runs["tuesday"]?.goalMinutes, 22)
        XCTAssertEqual(planPacks.runs["thursday"]?.goalMinutes, 31)
        XCTAssertEqual(planPacks.runs["saturday"]?.goalMinutes, 35)
        XCTAssertTrue(planPacks.runs["monday"]?.note?.contains("Zone 1") == true)
    }

    // MARK: A day's packs

    func testADayWithARunHasItBeforeTheGymWorkout() throws {
        let edits = PlanEdits()
        XCTAssertEqual(edits.packs(on: try day("monday"), planned: planPacks).map(\.id), ["run", "main"])
        XCTAssertEqual(edits.packs(on: try day("monday"), planned: planPacks).map(\.name), ["Recovery Run", "Pull A"])
        XCTAssertEqual(edits.packs(on: try day("wednesday"), planned: planPacks).map(\.id), ["main"])
    }

    func testSeveralPacksCanBeAddedReorderedAndTakenOff() throws {
        var edits = PlanEdits()
        let hiit = edits.savePack(Pack(id: "", name: "HIIT", kind: .intervals,
                                       intervals: IntervalWorkout(style: .hiit)), planned: planPacks)
        XCTAssertEqual(hiit, "pack-hiit")
        edits.savePack(calisthenics, on: "monday", planned: planPacks)
        edits.addPack(hiit, to: "monday", planned: planPacks)
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), ["run", "main", "pack-calisthenics", "pack-hiit"])

        edits.setPackIds(["main", "run", "pack-hiit"], on: "monday", planned: planPacks)
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), ["main", "run", "pack-hiit"])

        edits.removePack("run", from: "monday", planned: planPacks)
        edits.removePack("main", from: "monday", planned: planPacks)
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), ["main", "pack-hiit"],
                       "the gym workout can't be taken off a day")

        edits.deletePack(hiit)
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), ["main"])
        XCTAssertNil(edits.packs[hiit])
    }

    func testThePlansOwnListClearsTheChange() {
        var edits = PlanEdits()
        edits.removePack("run", from: "monday", planned: planPacks)
        XCTAssertFalse(edits.isEmpty)
        edits.addPack("run", to: "monday", planned: planPacks)
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), ["main", "run"])
        edits.setPackIds(["run", "main"], on: "monday", planned: planPacks)
        XCTAssertTrue(edits.isEmpty)
    }

    func testEditingThePlansRunMakesItTheUsersInTheSamePlace() throws {
        var edits = PlanEdits()
        var run = try XCTUnwrap(planPacks.runs["monday"])
        run.activity = .indoorRun
        run.goalMinutes = 25
        let id = edits.savePack(run, on: "monday", planned: planPacks)
        XCTAssertEqual(id, "pack-recovery-run")
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), [id, "main"])
        XCTAssertEqual(edits.packs[id]?.activity, .indoorRun)
        XCTAssertEqual(edits.packIds(on: "tuesday", planned: planPacks), ["run", "main"])
    }

    func testPacksSurviveSavingAndOldEditsDecodeWithNone() throws {
        var edits = PlanEdits()
        edits.savePack(calisthenics, on: "friday", planned: planPacks)
        try edits.save(to: context)
        XCTAssertEqual(PlanEdits.load(from: context), edits)

        let old = Data(#"{"days":{"monday":["pull-ups"]},"custom":{},"schedule":{},"planKeys":12}"#.utf8)
        let decoded = try JSONDecoder().decode(PlanEdits.self, from: old)
        XCTAssertTrue(decoded.packs.isEmpty)
        XCTAssertTrue(decoded.dayPacks.isEmpty)
    }

    // MARK: Sessions

    func testEachPackHasItsOwnSession() throws {
        let gym = try recorder.startSession(for: "monday", on: sept(7), isDeload: false)
        let own = try recorder.startSession(for: "monday", on: sept(7, hour: 7), isDeload: false, pack: calisthenics)
        let run = try recorder.startActivity(try XCTUnwrap(planPacks.runs["monday"]), dayKey: "monday", on: sept(7, hour: 5))
        XCTAssertNotEqual(gym.id, own.id)
        XCTAssertEqual(try recorder.session(for: "monday", on: sept(7))?.id, gym.id,
                       "the run started earlier is not the gym workout")
        XCTAssertEqual(try recorder.session(for: "monday", on: sept(7), pack: calisthenics.id)?.id, own.id)
        XCTAssertEqual(run.packId, "run")
        XCTAssertEqual(run.cardioActivity, .outdoorRun)
        XCTAssertEqual(run.packName, "Recovery Run")
        XCTAssertEqual(try recorder.sessions(for: "monday", on: sept(7)).count, 3)

        XCTAssertEqual(try recorder.donePackIds(for: "monday", on: sept(7)), [])
        try recorder.finish(run, at: sept(7, hour: 6))
        try recorder.finish(gym, at: sept(7, hour: 8))
        XCTAssertEqual(try recorder.donePackIds(for: "monday", on: sept(7)), ["run", "main"])
    }

    func testAStrengthPacksSetsAreHistoryAndAnIntervalSessionLogsNone() throws {
        let own = try recorder.startSession(for: "monday", on: sept(7), isDeload: false, pack: calisthenics)
        let log = try recorder.log(for: "push-up", in: own)
        try recorder.addSet(to: log, weight: 0, reps: 14, at: sept(7))
        XCTAssertEqual(try history.history(for: "push-up"), [[LoggedSet(weight: 0, reps: 14)]])

        let pack = try XCTUnwrap(Pack.starters.first)
        let circuit = try recorder.startActivity(pack, dayKey: "monday", on: sept(8))
        circuit.roundsDone = 3
        try context.save()
        XCTAssertTrue(circuit.logs.isEmpty)
        XCTAssertEqual(circuit.intervalPack, pack)
        XCTAssertEqual(circuit.activity, "core")
        XCTAssertEqual(try history.countedSetTimestamps().count, 1)
    }

    func testResettingADayUndoesItsPackChangesAndKeepsThePacks() throws {
        let monday = try day("monday")
        var edits = PlanEdits()
        let id = edits.savePack(Pack.starters[1].asNew, on: "monday", planned: planPacks)
        edits.removePack(Pack.runId, from: "monday", planned: planPacks)
        XCTAssertTrue(edits.isEdited(monday))

        edits.reset(monday)

        XCTAssertFalse(edits.isEdited(monday))
        XCTAssertEqual(edits.packIds(on: "monday", planned: planPacks), [Pack.runId, Pack.mainId])
        XCTAssertNotNil(edits.packs[id])
    }

    func testAPacksSessionKeepsItsDayKey() throws {
        // Push B's exercises under "friday" would move a gym session to "saturday"; a pack's stays.
        let pushB = try XCTUnwrap(shipped.days.first { $0.key == "saturday" }?.items.first { $0.kind == .weighted })
        let own = try recorder.startSession(for: "friday", on: sept(11), isDeload: false, pack: calisthenics)
        _ = try recorder.log(for: pushB.exerciseId, in: own)
        XCTAssertFalse(PlanKeyMigration.relocate(own))
        XCTAssertEqual(own.dayKey, "friday")
    }

    func testACardioSessionTravelsToTheOtherDevice() throws {
        let run = try recorder.startActivity(try XCTUnwrap(planPacks.runs["monday"]), dayKey: "monday", on: sept(7))
        run.distanceMeters = 5200
        run.activeSeconds = 1878
        run.floors = 4
        try recorder.finish(run, at: sept(7, hour: 7))

        let payload = try XCTUnwrap(SessionPayload(userInfo: SessionPayload(run).userInfo))
        let other = ModelContext(try RepCoachStore.makeContainer(inMemory: true))
        let stored = try payload.upsert(into: other)
        XCTAssertEqual(stored.packId, "run")
        XCTAssertEqual(stored.kind, .cardio)
        XCTAssertEqual(stored.cardioActivity, .outdoorRun)
        XCTAssertEqual(stored.distanceMeters, 5200)
        XCTAssertEqual(stored.floors, 4)
        XCTAssertFalse(stored.isMain)
    }

    func testAFinishedRunIsOneRowOfTheCSV() throws {
        let run = try recorder.startActivity(try XCTUnwrap(planPacks.runs["monday"]), dayKey: "monday", on: sept(7))
        run.distanceMeters = 5200
        run.activeSeconds = 1878.4
        try recorder.setEffort(4, on: run)
        XCTAssertEqual(SetsCSV.make(sessions: [run], names: [:], calendar: calendar).split(separator: "\n").count, 1,
                       "not finished: no row")
        try recorder.finish(run, at: sept(7, hour: 7))
        let lines = SetsCSV.make(sessions: [run], names: [:], calendar: calendar).split(separator: "\n")
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[1], "2026-09-07,06:00,Monday,Recovery Run,outdoorRun,,,,1878,,,\(run.id.uuidString),,4,5.20")
    }

    // MARK: Intervals

    func testAnIntervalScheduleRestsBetweenMovesAndRoundsOnly() {
        let a = IntervalWorkout.Move(name: "A", workSec: 30)
        let b = IntervalWorkout.Move(name: "B", reps: 10)
        let workout = IntervalWorkout(style: .hiit, moves: [a, b], restSec: 15, rounds: 2, roundRestSec: 60)
        let steps = IntervalSchedule.steps(for: workout)
        XCTAssertEqual(steps.map(\.phase), [.ready, .work, .rest, .work, .roundRest, .work, .rest, .work])
        XCTAssertEqual(steps.map(\.seconds), [5, 30, 15, nil, 60, 30, 15, nil])
        XCTAssertEqual(steps.map(\.move.name), ["A", "A", "B", "B", "A", "A", "B", "B"])
        XCTAssertEqual(steps.map(\.round), [1, 1, 1, 1, 2, 2, 2, 2])
        XCTAssertEqual(IntervalSchedule.estimatedSeconds(workout), 2 * (30 + 15 + 30) + 60)
        XCTAssertEqual(IntervalSchedule.rounds(completed: 1, of: workout), 0)
        XCTAssertEqual(IntervalSchedule.rounds(completed: 3, of: workout), 1)
        XCTAssertEqual(IntervalSchedule.rounds(completed: 4, of: workout), 2)
    }

    func testATimedMoveDoneEachSideHasAClockForEachSide() {
        let plank = IntervalWorkout.Move(name: "Side Plank", workSec: 30, perSide: true)
        let dead = IntervalWorkout.Move(name: "Dead Bug", reps: 10, perSide: true)
        let workout = IntervalWorkout(style: .core, moves: [plank, dead], restSec: 15, rounds: 1, roundRestSec: 0)
        let steps = IntervalSchedule.steps(for: workout, ready: 0)
        XCTAssertEqual(steps.map(\.phase), [.work, .work, .rest, .work])
        XCTAssertEqual(steps.map(\.side), [1, 2, nil, nil])
        XCTAssertEqual(steps.map(\.seconds), [30, 30, 15, nil])
        // Both sides of both moves: 30 + 30, the rest, and ten reps of three seconds twice.
        XCTAssertEqual(IntervalSchedule.estimatedSeconds(workout), 60 + 15 + 60)
    }

    func testZeroRestsAreLeftOutAndAnEmptyWorkoutHasNoSteps() {
        let a = IntervalWorkout.Move(name: "A", workSec: 20)
        let workout = IntervalWorkout(style: .hiit, moves: [a], restSec: 10, rounds: 3, roundRestSec: 0)
        XCTAssertEqual(IntervalSchedule.steps(for: workout, ready: 0).map(\.phase), [.work, .work, .work])
        XCTAssertTrue(IntervalSchedule.steps(for: IntervalWorkout(style: .core)).isEmpty)
    }

    func testStarterPacksAreSafeForTheLowerBack() throws {
        let database = try XCTUnwrap(ExerciseDatabase.shared)
        for pack in Pack.starters {
            let moves = try XCTUnwrap(pack.intervals?.moves)
            XCTAssertFalse(moves.isEmpty)
            for move in moves {
                let exercise = try XCTUnwrap(move.exerciseId.flatMap(database.exercise(id:)), move.name)
                XCTAssertLessThanOrEqual(exercise.injury["lowerBack"] ?? 0, 1, exercise.name)
                XCTAssertEqual(exercise.name, move.name)
            }
        }
    }

    func testPaceAndDistance() {
        XCTAssertEqual(Format.distance(5200), "5.20 km")
        XCTAssertEqual(Format.pace(seconds: 1878, meters: 5200), "6:01")
        XCTAssertNil(Format.pace(seconds: 60, meters: 10))
    }

    // MARK: Migration

    /// Opening a build 13 store keeps every session and set, its sessions are gym workouts, and pack sessions can
    /// be written beside them.
    func testABuild13StoreOpensAndTakesPackSessions() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("default.store")
        let sessionId = UUID()

        do {
            let schema = Schema([StoreBuild13.WorkoutSession.self, StoreBuild13.ExerciseLog.self,
                                 StoreBuild13.SetLog.self])
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let context = ModelContext(container)
            let session = StoreBuild13.WorkoutSession(id: sessionId, date: sept(7), dayKey: "monday")
            session.effort = 7
            context.insert(session)
            let log = StoreBuild13.ExerciseLog(exerciseId: "hammer-curl", order: 0)
            context.insert(log)
            log.session = session
            let set = StoreBuild13.SetLog(index: 1, weight: 12.5, reps: 11)
            context.insert(set)
            set.log = log
            try context.save()
        }

        let schema = Schema(RepCoachStore.models)
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        let context = ModelContext(container)
        let recorder = WorkoutRecorder(context: context, calendar: calendar)
        let session = try XCTUnwrap(try recorder.session(for: "monday", on: sept(7)))
        XCTAssertEqual(session.id, sessionId)
        XCTAssertTrue(session.isMain)
        XCTAssertEqual(session.kind, .strength)
        XCTAssertEqual(session.effort, 7)
        XCTAssertNil(session.distanceMeters)
        XCTAssertEqual(session.log(for: "hammer-curl")?.orderedSets.map(\.loggedSet), [LoggedSet(weight: 12.5, reps: 11)])

        let run = try recorder.startActivity(try XCTUnwrap(planPacks.runs["monday"]), dayKey: "monday", on: sept(7, hour: 8))
        run.distanceMeters = 3000
        try context.save()
        XCTAssertEqual(try recorder.sessions(for: "monday", on: sept(7)).count, 2)
    }
}

private extension Pack {
    /// A starter as the editor saves it: a new pack of the user's.
    var asNew: Pack {
        var copy = self
        copy.id = ""
        return copy
    }
}
