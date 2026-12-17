#if DEBUG
import SwiftUI
import RepCoachCore

/// Screenshots of the pack screens: `-demo YES -day monday -samplePacks YES -screen pack-run`.
extension ScreenScript {
    static func runPack(today: TodayModel, workout: WorkoutModel, packs: PackWorkoutModel,
                        path: Binding<[TodayView.Route]>, choosingOther: Binding<Bool>) {
        guard let screen = LaunchOptions.screen else { return }
        func open(_ pack: Pack) {
            packs.open(pack)
            path.wrappedValue = [.pack]
        }
        func quick(_ activity: CardioActivity) -> Pack {
            Pack(id: "quick-\(activity.rawValue)", name: activity.name, kind: .cardio, activity: activity)
        }
        /// A run under way: fourteen minutes and 1.9 km in.
        func startRun(_ pack: Pack, seconds: TimeInterval = 852, distance: Double? = 1940, floors: Int? = nil) {
            open(pack)
            packs.start()
            packs.health.pretendRunning(heartRate: 131, minutes: seconds / 60)
            packs.health.pretendCovered(distance: distance, floors: floors)
            packs.debugRun(seconds: seconds)
        }
        /// An interval workout on the first step of `phase` (with `left` of it to go).
        func startIntervals(_ pack: Pack, phase: IntervalStep.Phase, left: TimeInterval? = nil) {
            open(pack)
            packs.start()
            packs.health.pretendRunning(heartRate: 148, minutes: 3)
            // `-item <exerciseId>` picks that move's step.
            let wanted = LaunchOptions.item
            if let index = packs.steps.firstIndex(where: {
                $0.phase == phase && (wanted == nil || $0.move.exerciseId == wanted)
            }) {
                packs.debugRun(seconds: 190, step: index, left: left)
            }
        }
        let run = today.packs.first { $0.kind == .cardio }
        // A list the user made. On a day its exercises are in the day's list; alone it starts from Other workout.
        let own = today.planEdits.packs.values.first { $0.kind == .strength }
        let hiit = Pack.starters[1], core = Pack.starters[0]
        // The plan's own circuit on the day shown.
        let circuit = today.packs.first { $0.kind == .intervals }
        switch screen {
        case "own-pack":
            if let own { today.selectPack(own.id) }
        case "own-running":
            if let own {
                today.selectPack(own.id)
                workout.health.pretendRunning(heartRate: 118, minutes: 5)
            }
        case "own-set":
            if let own {
                today.selectPack(own.id)
                if let first = today.queue.upNext.first {
                    workout.open(first)
                    path.wrappedValue = [.workout]
                }
            }
        case "other":
            choosingOther.wrappedValue = true
        case "pack-ready":
            if let run { open(run) }
        case "pack-ready-hiit":
            open(hiit)
        case "pack-circuit":
            if let circuit { open(circuit) }
        case "pack-circuit-work":
            if let circuit { startIntervals(circuit, phase: .work, left: 18) }
        case "pack-run", "pack-controls":
            if let run { startRun(run) }
        case "run-warmup", "run-rep", "run-walk", "run-main", "run-done":
            // `-day tuesday`: the interval run in its warm up, third rep, a walk, or with every part over.
            if let run {
                startRun(run, seconds: 1030, distance: 2140)
                packs.health.pretendRunning(heartRate: 152, minutes: 17)
                switch screen {
                case "run-warmup": packs.debugRunPart(0, into: 140, meters: 320)
                case "run-rep": packs.debugRunPart(5, into: 58, meters: 160)
                case "run-walk": packs.debugRunPart(6, into: 34, meters: 40)
                case "run-main": packs.debugRunPart(1, into: 372, meters: 940)
                default: packs.debugRunPart(packs.runParts.count - 1, into: 300, meters: 600); packs.nextRunPart()
                }
            }
        case "pack-list":
            // Today while the run records, as the controls' List leaves it.
            if let run {
                startRun(run)
                path.wrappedValue = []
            }
        case "sessions-circuit":
            if let circuit { today.selectPack(circuit.id) }
        case "sessions-done":
            // Every session of the day finished, each its own workout.
            for pack in today.packs {
                let session = pack.kind == .strength
                    ? try? today.recorder.startSession(for: today.dayKey, on: .now, isDeload: false,
                                                       pack: pack.isMain ? nil : pack)
                    : try? today.recorder.startActivity(pack, dayKey: today.dayKey)
                if let session { try? today.recorder.finish(session) }
            }
            today.selectPack(nil)
        case "pack-cycle":
            startRun(quick(.indoorCycle), distance: nil)
        case "pack-stairs":
            startRun(quick(.stairMaster), distance: nil, floors: 34)
        case "pack-work":
            startIntervals(hiit, phase: .work, left: 18)
        case "pack-rest":
            startIntervals(hiit, phase: .rest, left: 21)
        case "pack-reps":
            startIntervals(core, phase: .work)
        case "pack-summary", "pack-effort":
            if let run {
                startRun(run, seconds: 1878, distance: 5200)
                Task {
                    await packs.finish()
                    packs.health.pretendStopped()
                    if screen == "pack-summary" {
                        try? await Task.sleep(for: .seconds(1))
                        packs.saveEffort(4)
                        // As Save does: the sheet goes, and its dismissal brings up the summary.
                        packs.effortPrompt = nil
                    }
                }
            }
        default:
            break
        }
    }
}
#endif
