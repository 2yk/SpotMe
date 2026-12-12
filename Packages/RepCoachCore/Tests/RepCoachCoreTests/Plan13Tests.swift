import XCTest
@testable import RepCoachCore

/// Plan 13 against the owner's "Daily Flex Training Plan" of 12 Dec 2026, running at Phase 1.
final class Plan13Tests: XCTestCase {
    let plan = try! Plan.bundled()

    func trained(_ key: String) -> [String] {
        (plan.days.first { $0.key == key }?.items ?? []).filter { $0.kind != .checklist }
            .map { "\($0.name) | \($0.display ?? "")" }
    }

    func testTheWeek() throws {
        XCTAssertEqual(plan.planVersion, 13)
        XCTAssertEqual(plan.deloadEveryNthWeek, 6)
        XCTAssertEqual(Set(plan.days.map(\.weekday)), Set(1...7))
        XCTAssertEqual(plan.withoutRuns().days.map(\.focus), [
            "Weights A · Upper Strength",
            "Weights B · Legs",
            "Calisthenics A · Upper Body + Core",
            "Calisthenics B · Legs + Core",
            "Weights C · Upper Muscle + Arms",
            "Calisthenics C · Core + Skills",
            "Active Recovery · Walk + Mobility",
        ])
    }

    func testWeightDays() {
        XCTAssertEqual(trained("monday"), [
            "Weighted Pull-ups | 5 × 3–5", "Incline DB Press | 4 × 6–10", "Chest-Supported DB Row | 4 × 8–10",
            "Seated DB Shoulder Press | 3 × 8–10", "Lat Pulldown | 3 × 10–12", "Face Pulls | 3 × 15",
        ])
        XCTAssertEqual(trained("tuesday"), [
            "Leg Press | 4 × 8–12", "Bulgarian Split Squat (DBs) | 3 × 8–10/leg", "Hip Thrust | 4 × 8–12",
            "Lying Hamstring Curl | 3 × 10–12", "Hip Abductor Machine | 2 × 15", "Hip Adductor Machine | 2 × 15",
            "Standing Calf Raise | 4 × 10–15", "Tibialis Raise | 2 × 15",
        ])
        XCTAssertEqual(trained("friday"), [
            "DB Bench Press | 3 × 8–12", "Single-Arm Cable Row | 3 × 10–12/side", "Low-to-High Cable Fly | 3 × 12–15",
            "Cable Lateral Raise | 4 × 12–15", "Reverse Pec Deck | 3 × 15", "DB Shrugs | 3 × 10–12",
            "Incline DB Curl | 3 × 8–12", "Preacher Curl | 3 × 10–12", "Overhead Cable Extension | 3 × 10–12",
            "Rope Pushdown | 3 × 12–15", "Wrist Curl | 2 × 15", "Reverse Curl | 2 × 15",
        ])
    }

    func testCalisthenicsDays() {
        XCTAssertEqual(trained("wednesday"), [
            "Pull-ups · Max Set | 1 × max", "Pull-ups · Volume Sets | 3 × 60%", "Dips | 3 × 8–12",
            "Push-Ups | 3 × 12–20", "Inverted Rows | 3 × 10–15", "Pike Push-Ups | 3 × 8–12", "Chin-ups | 3 × 6–10",
            "Ab Wheel Rollout | 3 × 6–10", "Hanging Leg Raise | 3 × 8–12",
        ])
        XCTAssertEqual(trained("thursday"), [
            "Pistol Squat to Box | 3 × 5–8/leg", "Walking Lunges | 3 × 10/leg", "Nordic Hamstring Curl | 3 × 4–6",
            "Single-Leg Glute Bridge | 3 × 10/leg", "Single-Leg Calf Raise | 3 × 15/leg", "Slow Step-Down | 2 × 8/leg",
            "Copenhagen Plank | 2 × 20s/side", "Side Plank with Reach | 3 × 30–45s/side",
            "Band Pallof Press | 3 × 10/side", "Hollow Body Hold | 3 × 20–30s",
        ])
        XCTAssertEqual(trained("saturday"), [
            "L-Sit | 3 × max hold", "Hanging Knee-to-Elbow | 3 × 8/side", "Wall Handstand Hold | 3 × 20–30s",
            "Plank Shoulder Taps | 3 × 20", "Farmer Carry (30 m) | 3 × 30 m", "Bird-Dog | 2 × 8/side",
            "Prone Superman | 2 × 10",
        ])
        XCTAssertEqual(trained("sunday"), [])
    }

    func testRunsAndCircuits() throws {
        let packs = plan.planPacks()
        XCTAssertEqual(plan.days.map { packs.ids(on: $0.key) }, [
            ["plan-monday-pull", "plan-monday-press", "plan-bike-rower-hiit"],
            ["run", "plan-tuesday-quads-glutes", "plan-tuesday-hams-hips", "plan-tuesday-calves-shins"],
            ["plan-wednesday-pull-ups-rows", "plan-wednesday-push-dips", "plan-wednesday-core-a", "plan-hiit-circuit"],
            ["run", "plan-thursday-single-leg", "plan-thursday-glutes-calves", "plan-thursday-core-b"],
            ["plan-friday-chest-back", "plan-friday-shoulders", "plan-friday-arms", "plan-friday-forearms",
             "plan-bike-sprints"],
            ["run", "plan-saturday-skills", "plan-saturday-core-c", "plan-saturday-grip"],
            ["main"],
        ])
        XCTAssertEqual(packs.runs["tuesday"]?.name, "Interval Run")
        XCTAssertNil(packs.runs["tuesday"]?.goalMinutes, "Intervals have no time goal")
        XCTAssertEqual(packs.runs["thursday"]?.goalMinutes, 30)
        XCTAssertEqual(packs.runs["saturday"]?.goalKm, 5)
        let circuits = plan.days.flatMap { $0.packs ?? [] }.compactMap(\.intervals)
        XCTAssertEqual(circuits.map(IntervalSchedule.estimatedMinutes), [9, 20, 10])
        XCTAssertEqual(circuits.map(\.moves.count), [1, 5, 8])
        XCTAssertEqual(circuits.map(\.rounds), [10, 4, 2])
    }

    func testEditingAPlanCircuitMakesItTheUsers() throws {
        let packs = plan.planPacks()
        let monday = try XCTUnwrap(plan.withoutRuns().days.first { $0.key == "monday" })
        var edits = PlanEdits()
        var circuit = try XCTUnwrap(packs.pack("plan-bike-rower-hiit", on: "monday"))
        circuit.intervals?.rounds = 8

        let id = edits.savePack(circuit, on: "monday", planned: packs)

        XCTAssertNotEqual(id, circuit.id)
        XCTAssertEqual(edits.packIds(on: "monday", planned: packs), ["plan-monday-pull", "plan-monday-press", id])
        edits.reset(monday)
        XCTAssertEqual(edits.packIds(on: "monday", planned: packs),
                       ["plan-monday-pull", "plan-monday-press", "plan-bike-rower-hiit"])
    }

    // MARK: Small packs

    private func gym(_ key: String) throws -> PlanDay {
        try XCTUnwrap(plan.withoutRuns().days.first { $0.key == key })
    }

    /// Every exercise and warmup of a day is in exactly one of its small packs, under an id no other pack has.
    func testTheSmallPacksHoldEachDaysList() throws {
        var ids: [String] = []
        for day in plan.withoutRuns().days where day.key != "sunday" {
            let parts = try XCTUnwrap(day.parts, day.key)
            XCTAssertEqual(parts.flatMap(\.exerciseIds).sorted(), day.items.map(\.exerciseId).sorted(), day.key)
            ids += parts.map(\.id)
        }
        XCTAssertNil(try gym("sunday").parts)
        XCTAssertEqual(ids.count, 18)
        XCTAssertEqual(Set(ids).count, 18)

        let saturday = try gym("saturday")
        let packs = PlanEdits().packs(on: saturday, planned: plan.planPacks())
        XCTAssertEqual(packs.map(\.name), ["Long Run", "Skills", "Core C", "Grip"])
        XCTAssertEqual(packs.dropFirst().map(\.summary), ["2 exercises", "4 exercises", "1 exercise"])
        XCTAssertEqual(packs[1].items?.map(\.name), ["Warmup", "L-Sit", "Wall Handstand Hold"])
    }

    /// The max set and the volume sets worked out from it are done together.
    func testVolumeSetsStayWithTheMaxSet() throws {
        let part = try XCTUnwrap(try gym("wednesday").parts?.first)
        XCTAssertTrue(part.exerciseIds.contains("max-rep-set"))
        XCTAssertTrue(part.exerciseIds.contains("volume-sets"))
    }

    func testAPlansSmallPackGoesOnAnyDay() throws {
        let packs = plan.planPacks()
        var edits = PlanEdits()

        edits.setDays(["saturday", "monday"], of: "plan-saturday-core-c", planned: packs)

        XCTAssertEqual(edits.days(holding: "plan-saturday-core-c", planned: packs), ["monday", "saturday"])
        let monday = edits.packs(on: try gym("monday"), planned: packs)
        XCTAssertEqual(monday.map(\.name), ["Pull", "Press", "Bike HIIT", "Core C"])
        XCTAssertEqual(monday.last?.items?.count, 4)

        edits.setDays(["saturday"], of: "plan-saturday-core-c", planned: packs)
        XCTAssertNil(edits.dayPacks["monday"], "Back to the plan's own list")
        XCTAssertNil(edits.dayPacks["saturday"])
    }

    /// Changed from the library, a plan's pack becomes the user's everywhere it was.
    func testChangingAPlansSmallPackFromTheLibraryChangesItOnEveryDay() throws {
        let packs = plan.planPacks()
        var edits = PlanEdits()
        edits.addPack("plan-saturday-core-c", to: "monday", planned: packs)
        var core = try XCTUnwrap(packs.pack("plan-saturday-core-c"))
        core.items?.removeLast()

        let id = edits.savePack(core, planned: packs)

        XCTAssertNotEqual(id, "plan-saturday-core-c")
        XCTAssertEqual(edits.days(holding: id, planned: packs), ["monday", "saturday"])
        XCTAssertEqual(edits.days(holding: "plan-saturday-core-c", planned: packs), [])
        XCTAssertEqual(edits.packs(on: try gym("saturday"), planned: packs).map(\.id),
                       ["run", "plan-saturday-skills", id, "plan-saturday-grip"])
    }

    func testSmallPacksCanAllComeOffADay() throws {
        let packs = plan.planPacks()
        var edits = PlanEdits()
        edits.setDays([], of: "plan-saturday-grip", planned: packs)
        edits.removePack("plan-saturday-skills", from: "saturday", planned: packs)
        edits.removePack("plan-saturday-core-c", from: "saturday", planned: packs)

        XCTAssertEqual(edits.packs(on: try gym("saturday"), planned: packs).map(\.id), ["run"],
                       "No gym workout comes back")
    }

    /// A day's list saved while it was one gym workout: the small packs take its place.
    func testASavedGymWorkoutBecomesTheSmallPacks() throws {
        var edits = PlanEdits()
        edits.dayPacks["monday"] = ["plan-bike-rower-hiit", "main"]

        XCTAssertEqual(edits.packIds(on: "monday", planned: plan.planPacks()),
                       ["plan-bike-rower-hiit", "plan-monday-pull", "plan-monday-press"])
    }

    /// A date already logged as one gym workout stays one.
    func testADayCanBeReadAsOneWorkout() throws {
        let whole = plan.planPacks().whole("monday")
        XCTAssertEqual(whole.ids(on: "monday"), ["main", "plan-bike-rower-hiit"])
        XCTAssertNotNil(whole.parts["tuesday"])
    }

    /// Each small pack is its own session, and doing one leaves the others to do.
    @MainActor func testEachSmallPackIsItsOwnSession() throws {
        let container = try RepCoachStore.makeContainer(inMemory: true)
        let recorder = WorkoutRecorder(context: container.mainContext)
        let packs = PlanEdits().packs(on: try gym("saturday"), planned: plan.planPacks()).filter { $0.kind == .strength }

        let skills = try recorder.startSession(for: "saturday", isDeload: false, pack: packs[0])
        try recorder.finish(skills)
        let core = try recorder.startSession(for: "saturday", isDeload: false, pack: packs[1])

        XCTAssertNotEqual(skills.id, core.id)
        XCTAssertEqual(skills.packName, "Skills")
        XCTAssertEqual(try recorder.donePackIds(for: "saturday"), ["plan-saturday-skills"])
    }

    func testEveryExerciseKeepsItsIdAndHasAPrescription() {
        for day in plan.days {
            let ids = day.items.map(\.exerciseId)
            XCTAssertEqual(ids.count, Set(ids).count, day.key)
            // An id that was renamed once would be moved away from the plan at the next launch.
            XCTAssertEqual(ids.map(ExerciseIdRenames.current), ids, day.key)
            for item in day.items where item.kind == .weighted {
                XCTAssertNotNil(Prescription(item: item), "\(day.key): \(item.name)")
            }
        }
    }
}
