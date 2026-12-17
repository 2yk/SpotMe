import Foundation
import OSLog
import SwiftData
import RepCoachCore

/// A cardio or interval pack on the watch: its ready screen, the running session and what follows it. Each is its
/// own session and Health workout. Strength packs run through `WorkoutModel`, set by set.
@MainActor @Observable
final class PackWorkoutModel {
    enum Phase: Equatable {
        case ready, running
    }

    struct Summary: Identifiable {
        let id = UUID()
        var title: String
        var savedToHealth: Bool
        var seconds: TimeInterval
        var distance: Double?
        var floors: Int?
        /// Intervals: "3 of 3".
        var rounds: String?
        var averageHeartRate: Double?
        var energy: Double?
        var effort: Int?
    }

    let today: TodayModel
    let health: HealthWorkout

    /// The pack on screen; nil when there is none.
    private(set) var pack: Pack?
    private(set) var phase = Phase.ready
    /// Cardio: what this session is of. A run can be switched indoor or outdoor before starting.
    var activity: CardioActivity?

    private(set) var startedAt: Date?
    /// While paused: since when.
    private(set) var pausedAt: Date?
    @ObservationIgnored private var pausedFor: TimeInterval = 0

    /// Intervals.
    private(set) var steps: [IntervalStep] = []
    private(set) var stepIndex = 0
    /// The running step's clock; nil for a counted move.
    private(set) var countdown: Countdown?
    @ObservationIgnored private var movesDone = 0

    /// A run in reps: its parts and where it has got to. A timed part runs on `countdown`.
    private(set) var runParts: [RunPart] = []
    private(set) var runPosition = RunPosition()
    @ObservationIgnored private var repWatch: Task<Void, Never>?
    private static let runKey = "runInReps"

    var effortPrompt: WorkoutModel.EffortPrompt?
    var summary: Summary?
    var startProblem: String?
    @ObservationIgnored var onStartAttempted: (() -> Void)?
    @ObservationIgnored var onSessionFinished: ((WorkoutSession) -> Void)?
    @ObservationIgnored var onSessionDiscarded: ((UUID) -> Void)?

    @ObservationIgnored private var session: WorkoutSession?
    @ObservationIgnored private var finishedSession: WorkoutSession?
    @ObservationIgnored private var finishedWorkoutId: UUID?
    @ObservationIgnored private var pendingSummary: Summary?
    @ObservationIgnored private var alarms: [Task<Void, Never>] = []
    @ObservationIgnored private var goalWatch: Task<Void, Never>?
    @ObservationIgnored private var goalReached = false
    @ObservationIgnored private var finishing = false
    @ObservationIgnored private var keeper: Task<Void, Never>?

    init(today: TodayModel, health: HealthWorkout? = nil) {
        self.today = today
        self.health = health ?? .shared
    }

    var isRunning: Bool { phase == .running }
    var isPaused: Bool { pausedAt != nil }

    var step: IntervalStep? { steps.indices.contains(stepIndex) ? steps[stepIndex] : nil }

    /// Time since Start without the pauses.
    func elapsed(at date: Date = .now) -> TimeInterval {
        guard let startedAt else { return 0 }
        return max(0, (pausedAt ?? date).timeIntervalSince(startedAt) - pausedFor)
    }

    // MARK: Ready

    /// Shows a pack's ready screen. A session already running stays on screen instead.
    func open(_ pack: Pack) {
        guard phase == .ready, pack.kind != .strength else { return }
        self.pack = pack
        activity = pack.activity
        steps = pack.intervals.map { IntervalSchedule.steps(for: $0) } ?? []
        stepIndex = 0
    }

    /// Leaves the ready screen.
    func close() {
        guard phase == .ready else { return }
        pack = nil
    }

    // MARK: Running

    func start() {
        guard var done = pack, phase == .ready else { return }
        if done.kind == .intervals, steps.isEmpty { return }
        if let activity, activity != done.activity {
            // A run switched indoor or outdoor is named for what was run, unless the plan or the user named it.
            if done.name == done.activity?.name { done.name = activity.name }
            done.activity = activity
        }
        closeCutOff()
        do {
            session = try today.recorder.startActivity(done, dayKey: today.dayKey)
        } catch {
            Logger.store.error("Couldn't start the session: \(error.localizedDescription)")
            return
        }
        pack = done
        phase = .running
        startedAt = .now
        pausedAt = nil
        pausedFor = 0
        movesDone = 0
        goalReached = false
        if done.kind == .intervals {
            begin(0)
        } else if let reps = done.runReps {
            startReps(reps)
        } else {
            countDownGoal()
            watchGoal()
        }
        keepTime()
        startHealth(done)
    }

    func pause() {
        guard isRunning, pausedAt == nil else { return }
        pausedAt = .now
        cancelAlarms()
        countdown?.pause()
        health.pause()
        noteTime()
    }

    func resume() {
        guard isRunning, let since = pausedAt else { return }
        pausedFor += Date.now.timeIntervalSince(since)
        pausedAt = nil
        if var running = countdown {
            running.resume()
            countdown = running
            schedule(running)
        }
        health.resume()
    }

    /// The step ran out, or Done on a counted move.
    func stepDone() {
        if !runParts.isEmpty { return nextRunPart() }
        if pack?.kind == .cardio { return reachGoal() }
        // A move done each side counts once both are.
        if step?.phase == .work, step?.side != 1 {
            movesDone += 1
            noteRounds()
        }
        advance()
    }

    /// Skip: on to the next step; a skipped move isn't counted.
    func skipStep() {
        resume()
        advance()
    }

    /// Ends the session, saves it to Health when saving is on, and asks how hard it was.
    func finish() async {
        guard phase == .running, !finishing, let session, let pack else { return }
        finishing = true
        defer { finishing = false }
        stopTimers()
        let seconds = elapsed()
        let distance = health.distance
        let floors = health.floors
        let average = health.averageHeartRate
        let energy = health.energy
        let workoutId: UUID?
        if today.settings.healthWorkouts {
            workoutId = await health.finish()
        } else {
            health.discard()
            workoutId = nil
        }
        if let workoutId { session.saveWorkout(workoutId) }
        // The time noted while it ran gives way to the whole of it.
        session.activeSeconds = nil
        session.addPart(seconds: seconds, energy: energy, averageHeartRate: average)
        session.distanceMeters = distance
        session.floors = floors
        var rounds: String?
        if let intervals = pack.intervals {
            // After a relaunch the count of moves is gone; the rounds noted on the session are not.
            let done = max(IntervalSchedule.rounds(completed: movesDone, of: intervals), session.roundsDone ?? 0)
            session.roundsDone = done
            rounds = "\(done) of \(intervals.rounds)"
        }
        do {
            try today.recorder.finish(session)
        } catch {
            Logger.store.error("Couldn't finish the session: \(error.localizedDescription)")
        }
        onSessionFinished?(session)
        Haptics.play(.done)
        finishedSession = session
        finishedWorkoutId = workoutId
        pendingSummary = Summary(title: pack.name, savedToHealth: workoutId != nil, seconds: seconds,
                                 distance: distance, floors: floors, rounds: rounds,
                                 averageHeartRate: average, energy: energy)
        let initial = today.lastEffort() ?? 5
        clear()
        // The day's next session takes Today's place.
        today.selectPack(nil)
        effortPrompt = WorkoutModel.EffortPrompt(initial: initial)
    }

    /// Throws the session away: nothing is kept here, on the phone or in Health.
    func discard() {
        guard phase == .running else { return }
        stopTimers()
        VoicePlayer.shared.stop()
        health.discard()
        if let session {
            let id = session.id
            do {
                try today.recorder.delete(session)
                onSessionDiscarded?(id)
            } catch {
                Logger.store.error("Couldn't discard the session: \(error.localizedDescription)")
            }
        }
        clear()
        today.refresh()
    }

    // MARK: A run in reps

    /// The part on now; nil once the last is over.
    var runPart: RunPart? { runParts.indices.contains(runPosition.index) ? runParts[runPosition.index] : nil }

    /// The part's time so far, without pauses.
    func partSeconds(at date: Date = .now) -> TimeInterval { max(0, elapsed(at: date) - runPosition.startSeconds) }

    /// Metres covered in the part on now.
    var partMeters: Double {
        guard let start = runPosition.startMeters, let now = health.distance else { return 0 }
        return max(0, now - start)
    }

    /// On to the next part: at the end of its time or distance, or on a tap.
    func nextRunPart() {
        guard isRunning, runPart != nil else { return }
        resume()
        runPosition = RunPosition(index: runPosition.index + 1, startSeconds: elapsed(), startMeters: health.distance)
        beginRunPart()
    }

    private func startReps(_ reps: RunIntervals) {
        runParts = reps.parts(indoors: activity == .indoorRun)
        runPosition = RunPosition(startMeters: health.distance)
        beginRunPart()
        watchReps(reps)
    }

    /// A haptic to say what starts, and the clock of a timed part.
    private func beginRunPart() {
        cancelAlarms()
        countdown = nil
        rememberRun()
        guard let part = runPart else {
            Haptics.play(.done)
            return say([VoiceCues.runDone])
        }
        Haptics.play(part.kind == .run ? .work : .rest)
        say([VoiceCues.start(part, of: pack?.runIntervals?.reps ?? 0)])
        time(part)
    }

    /// Runs the clock of a timed part from where the part is.
    private func time(_ part: RunPart) {
        guard let seconds = part.seconds else { return }
        let clock = Countdown(seconds: TimeInterval(seconds), from: .now.addingTimeInterval(-partSeconds()))
        countdown = clock
        schedule(clock)
    }

    /// Ends a rep at its distance. With no distance from the watch after half a minute, the rep is timed at the
    /// target speed instead.
    private func watchReps(_ reps: RunIntervals) {
        repWatch?.cancel()
        repWatch = Task { [weak self] in
            var warned = -1
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, self.isRunning else { return }
                guard !self.isPaused, let part = self.runPart else { continue }
                // Where the part began, for its distance and pace, once the watch has any to give.
                if self.runPosition.startMeters == nil { self.runPosition.startMeters = self.health.distance }
                guard let meters = part.meters, self.countdown == nil else { continue }
                if self.runPosition.startMeters == nil {
                    if self.partSeconds() >= 30, let seconds = reps.repSeconds {
                        self.time(RunPart(kind: .run, rep: part.rep, seconds: seconds))
                    }
                } else if self.partMeters >= Double(meters) {
                    self.nextRunPart()
                } else if warned != self.runPosition.index,
                          Double(meters) - self.partMeters <= VoiceCues.warnMeters {
                    warned = self.runPosition.index
                    self.say([VoiceCues.fiftyLeft])
                }
            }
        }
    }

    /// Where the run has got to, kept so that a relaunch mid-run carries on from there.
    private struct RunMemory: Codable {
        var session: UUID
        var reps: RunIntervals
        var indoors: Bool
        var position: RunPosition
    }

    private func rememberRun() {
        guard let session, let reps = pack?.runIntervals else { return }
        let memory = RunMemory(session: session.id, reps: reps, indoors: activity == .indoorRun,
                               position: runPosition)
        UserDefaults.standard.set(try? JSONEncoder().encode(memory), forKey: Self.runKey)
    }

    private func recallRun(of found: WorkoutSession) {
        guard let data = UserDefaults.standard.data(forKey: Self.runKey),
              let memory = try? JSONDecoder().decode(RunMemory.self, from: data),
              memory.session == found.id else { return }
        pack?.runIntervals = memory.reps
        runParts = memory.reps.parts(indoors: memory.indoors)
        runPosition = memory.position
        if let part = runPart { time(part) }
        // Picked up paused: the part's clock waits too.
        if isPaused {
            cancelAlarms()
            countdown?.pause()
        }
        watchReps(memory.reps)
    }

    // MARK: Effort and summary

    func saveEffort(_ effort: Int) {
        pendingSummary?.effort = effort
        if let session = finishedSession {
            try? today.recorder.setEffort(effort, on: session)
            onSessionFinished?(session)
        }
        if let id = finishedWorkoutId {
            Task { await health.saveEffort(effort, workoutId: id) }
        }
    }

    func effortClosed() {
        effortPrompt = nil
        summary = pendingSummary
        pendingSummary = nil
        finishedSession = nil
        finishedWorkoutId = nil
    }

    // MARK: Relaunch

    /// The system relaunched the app with a workout running. A cardio session carries on, a strength list comes
    /// back on Today, and an interval session, which can't find its place again, is finished and saved. The gym
    /// workout is `WorkoutModel`'s. True when a cardio session is running again.
    func restore() -> Bool {
        guard pack == nil, health.isActive, let recorded = health.recovered else { return false }
        health.recovered = nil
        guard recorded != .traditionalStrengthTraining else { return false }
        let unfinished = (try? today.context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.endedAt == nil && $0.packKind != nil },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        let list = recorded == .functionalStrengthTraining
        guard let found = unfinished.first(where: {
            ($0.kind == .strength) == list && today.calendar.isDateInToday($0.date)
        }) else { return false }
        if list {
            today.selectPack(found.packId)
            return false
        }
        session = found
        pack = found.intervalPack ?? Pack(id: found.packId ?? "", name: found.packName ?? "Cardio", kind: .cardio,
                                          activity: found.cardioActivity)
        activity = found.cardioActivity
        phase = .running
        startedAt = health.startedAt ?? found.date
        pausedFor = max(0, Date.now.timeIntervalSince(startedAt ?? .now) - (health.elapsed ?? 0))
        pausedAt = health.state == .paused ? .now : nil
        if pack?.kind == .intervals {
            Task { await finish() }
            return false
        }
        recallRun(of: found)
        if runParts.isEmpty {
            countDownGoal()
            watchGoal()
        }
        keepTime()
        return true
    }

    // MARK: Internals

    private func begin(_ index: Int) {
        cancelAlarms()
        stepIndex = index
        guard let step else { return }
        switch step.phase {
        case .work: Haptics.play(.work)
        case .rest, .roundRest: Haptics.play(.rest)
        case .ready: break
        }
        say(VoiceCues.start(step, after: index > 0 ? steps[index - 1] : nil,
                            rounds: pack?.intervals?.rounds ?? step.round))
        countdown = step.seconds.map { Countdown(seconds: TimeInterval($0)) }
        if let countdown { schedule(countdown) }
    }

    private func advance() {
        if stepIndex + 1 < steps.count {
            begin(stepIndex + 1)
        } else {
            say([VoiceCues.circuitDone])
            Task { await finish() }
        }
    }

    /// A warning ten seconds out (for a run, not a circuit's moves), the last seconds counted aloud (with a tick
    /// at 3, 2 and 1), then on to the next step.
    private func schedule(_ countdown: Countdown) {
        cancelAlarms()
        guard let end = countdown.endsAt else { return }
        let warnAt = end.addingTimeInterval(-10)
        if !switchWarning.isEmpty, countdown.duration >= 15, warnAt > .now {
            let lines = switchWarning
            // Held until the count, so that an audiobook pauses once for the switch.
            alarms.append(CountdownAlarm.after(warnAt) { [weak self] in self?.say(lines, holding: 6) })
        }
        for left in [3.0, 2, 1] where end.addingTimeInterval(-left) > .now {
            alarms.append(CountdownAlarm.after(end.addingTimeInterval(-left)) { Haptics.play(.tick) })
        }
        for left in VoiceCues.counts(for: countdown.duration) {
            let at = end.addingTimeInterval(-TimeInterval(left))
            guard at > .now, let line = VoiceCues.count(left) else { continue }
            alarms.append(CountdownAlarm.after(at) { [weak self] in self?.say([line]) })
        }
        alarms.append(CountdownAlarm.after(end) { [weak self] in self?.stepDone() })
    }

    /// What to say ten seconds before the clock on screen runs out.
    private var switchWarning: [VoiceLine] {
        if !runParts.isEmpty {
            let next = runPosition.index + 1
            return VoiceCues.warning(before: runParts.indices.contains(next) ? runParts[next] : nil)
        }
        return pack?.kind == .cardio ? [VoiceCues.tenLeft] : []
    }

    /// A goal in minutes runs down on screen, counted out at the end.
    private func countDownGoal() {
        guard let minutes = pack?.goalMinutes else { return }
        let seconds = TimeInterval(minutes * 60)
        let gone = elapsed()
        guard gone < seconds else {
            goalReached = true
            return
        }
        let clock = Countdown(seconds: seconds, from: .now.addingTimeInterval(-gone))
        countdown = clock
        schedule(clock)
        if isPaused {
            cancelAlarms()
            countdown?.pause()
        }
    }

    private func reachGoal() {
        cancelAlarms()
        countdown = nil
        guard !goalReached else { return }
        goalReached = true
        Haptics.play(.goal)
        say([VoiceCues.goal])
    }

    /// One haptic when the distance goal is reached; the session carries on. A goal in minutes has its own clock.
    private func watchGoal() {
        goalWatch?.cancel()
        goalWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, self.isRunning, let pack = self.pack else { return }
                let distance = pack.goalKm.map { (self.health.distance ?? 0) >= $0 * 1000 } ?? false
                if distance { self.reachGoal() }
            }
        }
    }

    private func startHealth(_ pack: Pack) {
        guard LaunchOptions.healthKit, health.isAvailable, health.state == .idle else { return }
        let saving = today.settings.healthWorkouts
        guard saving || health.access == .allowed else { return }
        let kind: HealthWorkout.Kind = switch pack.kind {
        case .cardio: .cardio(pack.activity ?? .indoorRun)
        case .intervals: pack.intervals?.style == .core ? .core : .hiit
        case .strength: .ownStrength
        }
        Task {
            let started = await health.start(kind)
            onStartAttempted?()
            // Finished or discarded while Health was still starting: nothing to record.
            guard isRunning else { return health.discard() }
            if started, isPaused { health.pause() }
            guard !started, saving else { return }
            startProblem = health.access == .denied
                ? WorkoutModel.accessDeniedMessage
                : "The Health workout didn't start. Your time is still being recorded."
        }
    }

    private func say(_ lines: [VoiceLine], holding: TimeInterval = 1.5) {
        guard today.settings.voiceCues, !lines.isEmpty else { return }
        VoicePlayer.shared.say(lines, holding: holding)
    }

    private func cancelAlarms() {
        alarms.forEach { $0.cancel() }
        alarms = []
    }

    /// Notes every few seconds how long the session has run, so that one cut off (the app closed with no Health
    /// workout to bring it back) keeps its time.
    private func keepTime() {
        keeper?.cancel()
        keeper = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled else { return }
                self?.noteTime()
            }
        }
    }

    private func noteTime() {
        guard isRunning, let session else { return }
        session.activeSeconds = elapsed()
        try? today.context.save()
    }

    private func noteRounds() {
        guard let session, let intervals = pack?.intervals else { return }
        session.roundsDone = IntervalSchedule.rounds(completed: movesDone, of: intervals)
        noteTime()
    }

    /// Before a new run or circuit: closes one cut off earlier. Nothing is recording when this is asked.
    private func closeCutOff() {
        for cut in (try? today.recorder.unfinishedActivities()) ?? [] {
            if (try? today.recorder.closeForgotten(cut)) == true { onSessionFinished?(cut) }
        }
    }

    private func stopTimers() {
        keeper?.cancel()
        keeper = nil
        cancelAlarms()
        goalWatch?.cancel()
        goalWatch = nil
        repWatch?.cancel()
        repWatch = nil
    }

    private func clear() {
        VoicePlayer.shared.endWorkout()
        phase = .ready
        pack = nil
        session = nil
        countdown = nil
        steps = []
        stepIndex = 0
        runParts = []
        runPosition = RunPosition()
        startedAt = nil
        pausedAt = nil
        UserDefaults.standard.removeObject(forKey: Self.runKey)
    }

    #if DEBUG
    /// Screenshots: part `index` of a run in reps, `into` seconds and `meters` along.
    func debugRunPart(_ index: Int, into: TimeInterval, meters: Double) {
        guard isRunning, runParts.indices.contains(index) else { return }
        cancelAlarms()
        countdown = nil
        runPosition = RunPosition(index: index, startSeconds: elapsed() - into,
                                  startMeters: (health.distance ?? 0) - meters)
        time(runParts[index])
    }

    /// Screenshots: the running screen as it looks `seconds` in, on step `step` of the intervals with `left` of it
    /// to go.
    func debugRun(seconds: TimeInterval, step: Int? = nil, left: TimeInterval? = nil) {
        guard isRunning else { return }
        startedAt = .now.addingTimeInterval(-seconds)
        guard let step, steps.indices.contains(step) else { return }
        begin(step)
        if let left, let length = steps[step].seconds {
            let shown = Countdown(seconds: TimeInterval(length), from: .now.addingTimeInterval(left - TimeInterval(length)))
            countdown = shown
            schedule(shown)
        }
    }
    #endif
}
