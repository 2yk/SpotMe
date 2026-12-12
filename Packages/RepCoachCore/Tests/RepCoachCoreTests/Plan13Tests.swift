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
            ["main", "plan-bike-rower-hiit"], ["run", "main"], ["main", "plan-hiit-circuit"], ["run", "main"],
            ["main", "plan-bike-sprints"], ["run", "main"], ["main"],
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
        XCTAssertEqual(edits.packIds(on: "monday", planned: packs), ["main", id])
        edits.reset(monday)
        XCTAssertEqual(edits.packIds(on: "monday", planned: packs), ["main", "plan-bike-rower-hiit"])
    }

    // MARK: One list a day

    private func day(_ key: String) throws -> PlanDay {
        try XCTUnwrap(plan.withoutRuns().days.first { $0.key == key })
    }

    /// The plan's week: a day is at most a run, one list of exercises (never split by muscle) and a HIIT circuit.
    func testADayIsItsRunOneListAndItsCircuit() throws {
        let names = try plan.withoutRuns().days.map { day in
            PlanEdits().sessions(on: day, planned: plan.planPacks()).map(\.name)
        }
        XCTAssertEqual(names, [["Weights A", "Bike HIIT"], ["Interval Run", "Weights B"],
                               ["Calisthenics A", "HIIT Circuit"], ["Tempo Run", "Calisthenics B"],
                               ["Weights C", "Bike Sprints"], ["Long Run", "Calisthenics C"], ["Active Recovery"]])
    }

    /// The list holds everything the day trains, core and arms included.
    func testTheListHoldsAllOfTheDaysExercises() throws {
        for day in plan.withoutRuns().days {
            let list = try XCTUnwrap(PlanEdits().sessions(on: day, planned: plan.planPacks()).first { $0.isMain })
            XCTAssertEqual(list.items?.map(\.exerciseId), day.items.map(\.exerciseId), day.key)
        }
    }

    /// A strength pack of the user's put on a day is not a workout beside the day's: its exercises join the list.
    func testAStrengthPackOnADayJoinsItsList() throws {
        let planned = plan.planPacks()
        let monday = try day("monday")
        var edits = PlanEdits()
        let extra = PlanItem(name: "Push-Up", exerciseId: "my-push-up", group: "Mine", kind: .reps, sets: 3,
                             repMin: 10, repMax: 15, restSec: 60)
        let already = try XCTUnwrap(monday.items.first { $0.exerciseId == "face-pulls" })
        edits.savePack(Pack(id: "", name: "Extras", kind: .strength, items: [extra, already]), on: "monday",
                       planned: planned)

        let sessions = edits.sessions(on: monday, planned: planned)

        XCTAssertEqual(sessions.map(\.name), ["Weights A", "Bike HIIT"])
        XCTAssertEqual(sessions.first?.items?.map(\.exerciseId), monday.items.map(\.exerciseId) + ["my-push-up"])
        XCTAssertEqual(edits.packs(on: monday, planned: planned).map(\.name), ["Weights A", "Bike HIIT", "Extras"],
                       "Plan still shows the pack, to change it or take it off")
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
