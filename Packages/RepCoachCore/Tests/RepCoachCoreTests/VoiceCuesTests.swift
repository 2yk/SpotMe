import XCTest
@testable import RepCoachCore

/// What the watch says, and that every line of the plan has a place in the list the clips are made from.
final class VoiceCuesTests: XCTestCase {
    /// The keys of voice/cues.json.
    private func listed() throws -> Set<String> {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("voice/cues.json"))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return Set(try XCTUnwrap(json["cues"] as? [String: String]).keys)
    }

    /// Every line of the list has its clip, and every clip its line.
    func testEveryLineHasAClip() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let files = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("voice/clips").path)
        let clips = Set(files.filter { $0.hasSuffix(".m4a") }.map { String($0.dropLast(4)) })
        XCTAssertEqual(try listed().symmetricDifference(clips), [])
    }

    private let run = RunIntervals(warmupSec: 600, reps: 6, repMeters: 400, kmh: 10, walkSec: 90, cooldownSec: 300)

    func testTheIntervalRun() {
        let keys = run.parts(indoors: false).map { VoiceCues.start($0, of: run.reps).key }
        XCTAssertEqual(keys, ["warmup", "run_1_of_6", "walk", "run_2_of_6", "walk", "run_3_of_6", "walk",
                              "run_4_of_6", "walk", "run_5_of_6", "walk", "run_6_of_6", "cooldown"])
    }

    func testARunWithOtherNumbersSaysNoWrongTime() {
        let other = RunIntervals(warmupSec: 300, reps: 8, repMeters: 200, kmh: 12, walkSec: 60, cooldownSec: 600)
        let keys = other.parts(indoors: false).map { VoiceCues.start($0, of: other.reps).key }
        XCTAssertEqual(keys.first, "warmup_plain")
        XCTAssertEqual(Array(keys[1...2]), ["run_1", "walk_plain"])
        XCTAssertEqual(Array(keys.suffix(2)), ["run_6_of_6", "cooldown_plain"])
    }

    func testEveryLineOfThePlanIsListed() throws {
        let listed = try listed()
        var lines = [VoiceCues.tenLeft, VoiceCues.restOver, VoiceCues.goal, VoiceCues.fiftyLeft,
                     VoiceCues.runDone, VoiceCues.circuitDone]
        lines += [1, 2, 3, 4, 5].compactMap(VoiceCues.count)
        lines += run.parts(indoors: false).map { VoiceCues.start($0, of: run.reps) }
        let plan = try Plan.bundled()
        let circuits = plan.days.flatMap { $0.packs ?? [] }.compactMap(\.intervals)
            + Pack.starters.compactMap(\.intervals)
        XCTAssertFalse(circuits.isEmpty)
        for circuit in circuits {
            let steps = IntervalSchedule.steps(for: circuit)
            for (index, step) in steps.enumerated() {
                lines += VoiceCues.start(step, after: index > 0 ? steps[index - 1] : nil, rounds: circuit.rounds)
            }
        }
        XCTAssertEqual(Set(lines.map(\.key)).subtracting(listed), [])
    }

    func testACircuitNamesTheMoveOnce() {
        let circuit = IntervalWorkout(style: .hiit, moves: [
            .init(exerciseId: "push-up", name: "Push-Up", workSec: 30),
            .init(exerciseId: "side-plank", name: "Side Plank", workSec: 30, perSide: true),
        ], restSec: 15, rounds: 2, roundRestSec: 30)
        let steps = IntervalSchedule.steps(for: circuit)
        let said = steps.enumerated().map { index, step in
            VoiceCues.start(step, after: index > 0 ? steps[index - 1] : nil, rounds: circuit.rounds).map(\.key)
        }
        XCTAssertEqual(said, [
            ["get_ready", "move_push-up"], ["go"],
            ["rest", "next", "move_side-plank"], ["go"], ["change_sides"],
            ["rest", "last_round", "move_push-up"], ["go"],
            ["rest", "next", "move_side-plank"], ["go"], ["change_sides"],
        ])
    }

    func testTheEndIsCountedFromFive() {
        XCTAssertEqual([6, 5, 4, 3, 2, 1, 0].compactMap { VoiceCues.count($0)?.key },
                       ["five", "four", "three", "two", "one"])
        XCTAssertEqual(VoiceCues.counts(for: 90), [5, 4, 3, 2, 1])
        XCTAssertEqual(VoiceCues.counts(for: 5), [3, 2, 1])
    }
}
