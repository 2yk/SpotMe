import SwiftUI
import WatchKit
import RepCoachCore

/// A cardio or interval pack: ready, then running between its controls (swipe right) and Now Playing (left).
struct PackScreen: View {
    @Environment(PackWorkoutModel.self) private var model
    /// Back to Today's list, while the session carries on.
    let onList: () -> Void

    var body: some View {
        if model.isRunning {
            PackPager(onList: onList).navigationBarBackButtonHidden(true)
        } else if let pack = model.pack {
            PackReadyView(pack: pack)
        }
    }
}

/// What is about to be done, and Start.
private struct PackReadyView: View {
    @Environment(PackWorkoutModel.self) private var model
    let pack: Pack

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: pt(5)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(pack.name).role(.titleXL).lineLimit(2).minimumScaleFactor(0.8)
                    Text(pack.kind == .cardio ? pack.goalText : pack.summary).role(.detail, Theme.text2)
                }
                .padding(.horizontal, pt(4))
                if model.activity?.isRun == true {
                    RunPlacePicker(selection: model.activity) { model.activity = $0 }
                }
                Button("Start") { model.start() }
                    .buttonStyle(PrimaryButtonStyle())
                if let note = pack.note {
                    Text(note)
                        .role(.small.weight(.medium), Theme.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, pt(4))
                }
                if let moves = pack.intervals?.moves {
                    ForEach(moves) { MoveRow(move: $0) }
                }
            }
            .padding(.horizontal, Metrics.side)
            .padding(.bottom, Metrics.bottom)
        }
    }

}

extension Pack {
    /// A cardio session's target: "Goal 5 km".
    var goalText: String {
        if let runReps, runReps.reps > 1 { return runReps.title }
        if let km = goalKm { return "Goal \(Format.weight(km)) km" }
        if let minutes = goalMinutes { return "Goal \(minutes) min" }
        return "No goal"
    }
}

/// Outdoor or Indoor, for a run about to start.
struct RunPlacePicker: View {
    let selection: CardioActivity?
    let choose: (CardioActivity) -> Void

    var body: some View {
        HStack(spacing: pt(4)) {
            place("Outdoor", .outdoorRun)
            place("Indoor", .indoorRun)
        }
    }

    private func place(_ title: String, _ activity: CardioActivity) -> some View {
        let selected = selection == activity
        return Button {
            choose(activity)
        } label: {
            Text(title)
                .role(.row.weight(.bold).size(13), selected ? .black : .white)
                .frame(maxWidth: .infinity, minHeight: pt(30))
                .background(Capsule().fill(selected ? Theme.volt : Theme.raised))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One move of a circuit and how much of it.
struct MoveRow: View {
    let move: IntervalWorkout.Move

    var body: some View {
        HStack(spacing: pt(6)) {
            Text(move.name).role(.row).lineLimit(2)
            Spacer(minLength: 0)
            Text(move.amount).role(.detail, Theme.text2)
        }
        .padding(EdgeInsets(top: pt(6), leading: pt(10), bottom: pt(6), trailing: pt(10)))
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
        .accessibilityElement(children: .combine)
    }
}

private struct PackPager: View {
    enum Page: Hashable {
        case controls, workout, nowPlaying
    }

    @Environment(PackWorkoutModel.self) private var model
    let onList: () -> Void
    @State private var page = Page.workout

    var body: some View {
        TabView(selection: $page) {
            PackControls(onResume: { withAnimation(.snappy) { page = .workout } }, onList: onList)
                .tag(Page.controls)
            Group {
                if model.pack?.kind == .intervals {
                    IntervalsLiveView()
                } else if model.runParts.isEmpty {
                    CardioLiveView()
                } else {
                    RunRepsLiveView()
                }
            }
            .tag(Page.workout)
            NowPlayingView()
                .toolbar(.hidden, for: .navigationBar)
                .tag(Page.nowPlaying)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea(edges: .bottom)
        #if DEBUG
        .task { if LaunchOptions.screen == "pack-controls" { page = .controls } }
        #endif
    }
}

/// Pause or Resume, End, which asks: Finish, Discard or Keep going, and the day's List.
private struct PackControls: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(HealthWorkout.self) private var health
    let onResume: () -> Void
    let onList: () -> Void
    @State private var ending = false

    var body: some View {
        VStack(spacing: pt(8)) {
            HStack(alignment: .firstTextBaseline, spacing: pt(8)) {
                PackElapsed(role: .titleXL)
                if let bpm = health.heartRate {
                    HStack(spacing: pt(3)) {
                        Image(systemName: "heart.fill").font(.system(size: pt(12), weight: .bold))
                        Text("\(Int(bpm.rounded()))").role(.row.weight(.bold), Theme.red)
                    }
                    .foregroundStyle(Theme.red)
                }
            }
            HStack(spacing: pt(6)) {
                if model.isPaused {
                    ControlButton(title: "Resume", symbol: "play.fill", tint: Theme.mint) {
                        model.resume()
                        onResume()
                    }
                } else {
                    ControlButton(title: "Pause", symbol: "pause.fill", tint: Theme.amber) { model.pause() }
                }
                ControlButton(title: "End", symbol: "xmark", tint: Theme.red) { ending = true }
            }
            HStack(spacing: pt(6)) {
                ControlButton(title: "List", symbol: "list.bullet", tint: nil, action: onList)
                if model.today.settings.voiceCues { VoiceButton(style: .tile) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.side)
        .padding(.top, Metrics.top)
        .ignoresSafeArea()
        .sheet(isPresented: $ending) { PackEndSheet() }
    }
}

/// Finish, Discard workout or Keep going. Discard asks once more, as a list's End does.
private struct PackEndSheet: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var discarding = false

    var body: some View {
        Group {
            if discarding { discard } else { end }
        }
        .screenColumn(top: Metrics.sheetTop)
        .barTitle(discarding ? "Discard?" : "", .white, close: true)
    }

    private var end: some View {
        VStack(spacing: pt(4)) {
            Text("End workout?")
                .role(.title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, pt(4))
            Button("Finish") {
                dismiss()
                Task { await model.finish() }
            }
            .buttonStyle(PrimaryButtonStyle(height: 40))
            Button("Discard workout") { withAnimation(.snappy) { discarding = true } }
                .buttonStyle(NeutralButtonStyle(height: 34, label: Theme.red, font: .row.weight(.bold).size(14)))
            Button("Keep going") { dismiss() }
                .buttonStyle(NeutralButtonStyle(height: 34, font: .row.weight(.bold).size(14)))
        }
    }

    private var discard: some View {
        VStack(spacing: pt(4)) {
            Text("This session is deleted: nothing is kept here, on your iPhone or in Health.")
                .role(.detail, Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, pt(4))
            Spacer(minLength: 0)
            Button("Discard") {
                dismiss()
                model.discard()
            }
            .buttonStyle(PrimaryButtonStyle(tint: Theme.red, height: 38))
            Button("Keep it") { dismiss() }
                .buttonStyle(NeutralButtonStyle(height: 34, font: .row.weight(.bold).size(14)))
        }
    }
}

/// The session's time without pauses, amber while paused.
private struct PackElapsed: View {
    @Environment(PackWorkoutModel.self) private var model
    let role: TextRole

    var body: some View {
        TimelineView(.periodic(from: model.startedAt ?? .now, by: 1)) { context in
            let seconds = Int(model.elapsed(at: context.date))
            Text(Format.clock(seconds))
                .role(role, model.isPaused ? Theme.amber : Theme.volt, single: true)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("pack-elapsed")
        }
    }
}

/// Time, then what the activity measures: distance and pace for a run, floors for the Stair Master, heart rate and
/// kcal for all of them.
private struct CardioLiveView: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(HealthWorkout.self) private var health

    var body: some View {
        VStack(spacing: pt(4)) {
            GoalClock()
            if let pack = model.pack, pack.goalMinutes != nil || pack.goalKm != nil {
                GoalBar(pack: pack)
            }
            if model.activity?.tracksDistance == true {
                HStack(spacing: pt(4)) {
                    StatCard(label: "km", value: health.distance.map { String(format: "%.2f", $0 / 1000) } ?? "--")
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        StatCard(label: "/km", value: health.distance.flatMap {
                            Format.pace(seconds: model.elapsed(at: context.date), meters: $0)
                        } ?? "--")
                    }
                }
            }
            HStack(spacing: pt(4)) {
                if model.activity?.tracksFloors == true {
                    StatCard(label: "Floors", value: health.floors.map { "\($0)" } ?? "--")
                }
                StatCard(label: "bpm", value: health.heartRate.map { "\(Int($0.rounded()))" } ?? "--",
                         tint: Theme.red)
                if model.activity?.tracksFloors != true {
                    StatCard(label: "kcal", value: health.energy.map { "\(Int($0.rounded()))" } ?? "--")
                }
            }
            Spacer(minLength: 0)
        }
        .screenColumn()
        .barTitle(model.pack?.name ?? "", model.isPaused ? Theme.amber : Theme.volt)
    }
}

/// What is left of a goal, running down: of the minutes as a countdown, of the kilometres as what there is still
/// to cover. With no goal, or past it, the time so far.
private struct GoalClock: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(HealthWorkout.self) private var health

    var body: some View {
        if let countdown = model.countdown {
            CountdownDigits(countdown: countdown)
        } else if let km = model.pack?.goalKm, km * 1000 > (health.distance ?? 0) {
            DistanceLeft(meters: km * 1000 - (health.distance ?? 0))
        } else {
            PackElapsed(role: .timer)
        }
    }
}

/// "4.62 km", or under a kilometre "240 m": to the next ten metres, since the distance arrives in steps.
private struct DistanceLeft: View {
    let meters: Double

    var body: some View {
        let metres = Int((max(0, meters) / 10).rounded(.up)) * 10
        Text(metres >= 1000 ? String(format: "%.2f km", Double(metres) / 1000) : "\(metres) m")
            .role(.timer, .white, single: true)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityIdentifier("distance-left")
    }
}

/// How far toward the goal: "of 30 min" over a line that fills.
private struct GoalBar: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(HealthWorkout.self) private var health
    let pack: Pack

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let done: Double = if let km = pack.goalKm {
                (health.distance ?? 0) / (km * 1000)
            } else {
                model.elapsed(at: context.date) / Double(max(1, pack.goalMinutes ?? 1) * 60)
            }
            HStack(spacing: pt(6)) {
                Capsule()
                    .fill(Theme.raised)
                    .overlay(alignment: .leading) {
                        GeometryReader { geometry in
                            Capsule()
                                .fill(done >= 1 ? Theme.mint : Theme.volt)
                                .frame(width: geometry.size.width * min(1, max(0, done)))
                        }
                    }
                    .frame(height: pt(6))
                Text(pack.summary).role(.small, done >= 1 ? Theme.mint : Theme.text2).fixedSize()
            }
            .padding(.horizontal, pt(4))
        }
    }
}

struct StatCard: View {
    let label: String
    let value: String
    var tint: Color = .white

    var body: some View {
        VStack(spacing: 0) {
            Text(value)
                .role(TextRole(size: 22, line: 24, weight: .bold), tint, single: true)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            Text(label).role(.eyebrow, Theme.text3, single: true).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, pt(4))
        .surface(radius: 14)
        .accessibilityElement(children: .combine)
    }
}

/// One step: what it is, the time left (or the reps and Done), the move, and where in the workout it is. The line
/// round the edge runs with the countdown.
private struct IntervalsLiveView: View {
    @Environment(PackWorkoutModel.self) private var model

    var body: some View {
        ZStack {
            if let countdown = model.countdown { EdgeCountdown(countdown: countdown, tint: tint) }
            if let step = model.step { content(step) }
        }
        .barTitle(model.pack?.name ?? "", model.isPaused ? Theme.amber : tint, edge: true)
    }

    private var tint: Color {
        model.step?.phase == .work ? Theme.volt : Theme.ice
    }

    private func content(_ step: IntervalStep) -> some View {
        VStack(spacing: pt(1)) {
            Text(phaseName(step)).role(.eyebrow, model.isPaused ? Theme.amber : tint)
            if let countdown = model.countdown {
                CountdownDigits(countdown: countdown)
            } else {
                Text(step.move.amount)
                    .role(TextRole(size: 40, line: 50, weight: .heavy), .white, single: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            HStack(spacing: pt(6)) {
                if let exercise = step.move.exerciseId.flatMap(ExerciseFigure.of(exerciseId:)) {
                    FigureView(exercise: exercise, yaw: exercise.figure.yaw, size: pt(56),
                               moving: step.phase == .work && !model.isPaused)
                }
                Text(step.move.name)
                    .role(.title)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Text(detail(step)).role(.small, Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            HStack(spacing: pt(6)) {
                if step.phase == .work, step.seconds == nil {
                    Button("Done") { model.stepDone() }
                        .buttonStyle(PrimaryButtonStyle(height: 38))
                }
                Button { model.skipStep() } label: {
                    Image(systemName: "forward.end.fill").font(.system(size: pt(13), weight: .bold))
                }
                .buttonStyle(RoundButtonStyle())
                .accessibilityLabel("Skip")
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, pt(18))
        .padding(.top, pt(42))
        .padding(.bottom, pt(17))
        .ignoresSafeArea()
    }

    private func phaseName(_ step: IntervalStep) -> String {
        if model.isPaused { return "Paused" }
        return switch step.phase {
        case .ready: "Get ready"
        case .work: step.side.map { $0 == 1 ? "Work · one side" : "Work · other side" } ?? "Work"
        // Where the plan calls the time between moves easy (bike or rower), so does the screen.
        case .rest, .roundRest:
            model.pack?.note?.localizedCaseInsensitiveContains("easy") == true ? "Easy · next"
                : step.phase == .rest ? "Rest · next" : "Round rest · next"
        }
    }

    private func detail(_ step: IntervalStep) -> String {
        guard let intervals = model.pack?.intervals else { return "" }
        let move = "Move \(step.index + 1)/\(intervals.moves.count)"
        let round = intervals.rounds > 1 ? "Round \(step.round)/\(intervals.rounds) · " : ""
        // Before a counted move the amount is what's coming; during a timed one the clock already says it.
        let next = step.phase == .work || step.move.amount.isEmpty ? "" : " · \(step.move.amount)"
        return round + move + next
    }
}

/// A run in parts: what to do now, how much of it is left and what comes next. The line round the edge runs down
/// with the time or the distance.
private struct RunRepsLiveView: View {
    @Environment(PackWorkoutModel.self) private var model
    @Environment(HealthWorkout.self) private var health
    @Environment(\.dimmed) private var dimmed

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ZStack {
                edge
                content(at: context.date)
            }
        }
        .barTitle(model.pack?.name ?? "", tint, edge: true)
    }

    private var tint: Color {
        if model.isPaused { return Theme.amber }
        return switch model.runPart?.kind {
        case .run: Theme.volt
        case .warmUp, .walk, .coolDown: Theme.ice
        case nil: Theme.mint
        }
    }

    @ViewBuilder private var edge: some View {
        if let countdown = model.countdown {
            EdgeCountdown(countdown: countdown, tint: tint)
        } else if let meters = model.runPart?.meters {
            EdgeTimer(left: max(0, 1 - model.partMeters / Double(meters)), tint: tint,
                      state: dimmed ? .alwaysOn : model.isPaused ? .paused : .normal)
        }
    }

    private func content(at date: Date) -> some View {
        VStack(spacing: pt(1)) {
            Text(title).role(.eyebrow, tint)
            clock
            Text(line).role(.title).lineLimit(1).minimumScaleFactor(0.7)
            Text(detail(at: date)).role(.small, Theme.text2).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            action
        }
        .padding(.horizontal, pt(18))
        .padding(.top, pt(42))
        .padding(.bottom, pt(17))
        .ignoresSafeArea()
    }

    @ViewBuilder private var clock: some View {
        if let countdown = model.countdown {
            CountdownDigits(countdown: countdown)
        } else if let meters = model.runPart?.meters {
            DistanceLeft(meters: Double(meters) - model.partMeters)
        } else {
            PackElapsed(role: .timer)
        }
    }

    private var reps: RunIntervals? { model.pack?.runIntervals }

    private var title: String {
        if model.isPaused { return "Paused" }
        guard let part = model.runPart else { return "Done" }
        return switch part.kind {
        case .warmUp: "Warm up"
        case .run: (reps?.reps ?? 1) > 1 ? "Run \(part.rep) of \(reps?.reps ?? part.rep)" : "Run"
        case .walk: "Walk"
        case .coolDown: "Cool down"
        }
    }

    private var line: String {
        guard let reps else { return "" }
        guard let part = model.runPart else { return "\(reps.title) done" }
        switch part.kind {
        case .warmUp: return "Then \(reps.title)"
        case .run: return reps.target ?? speed(reps)
        case .walk: return "Next: run \(part.rep + 1) of \(reps.reps)"
        case .coolDown: return "Easy"
        }
    }

    /// Heart rate and distance; in a rep outdoors, the rep's own pace once there is enough to go on.
    private func detail(at date: Date) -> String {
        var parts: [String] = []
        // The wrist's distance on a treadmill is too rough for a pace.
        if model.runPart?.kind == .run, model.activity != .indoorRun, model.partMeters >= 50,
           let now = Format.pace(seconds: model.partSeconds(at: date), meters: model.partMeters) {
            parts.append("Now \(now) /km")
        } else if let distance = health.distance {
            parts.append(String(format: "%.2f km", distance / 1000))
        }
        if let bpm = health.heartRate { parts.append("\(Int(bpm.rounded())) bpm") }
        return parts.joined(separator: " · ")
    }

    /// The speed for the treadmill, the pace for the road; a range when the plan gives one.
    private func speed(_ reps: RunIntervals) -> String {
        guard let kmh = reps.kmh else { return "Easy" }
        if model.activity == .indoorRun {
            let top = reps.maxKmh.map { "–\(Format.weight($0))" } ?? ""
            return "Treadmill \(Format.weight(kmh))\(top) km/h"
        }
        // The faster speed is the shorter pace, so it comes first.
        guard let fastest = reps.maxKmh else { return "Target \(pace(kmh)) /km" }
        return "\(pace(fastest))–\(pace(kmh)) /km"
    }

    private func pace(_ kmh: Double) -> String {
        let seconds = Int((3600 / kmh).rounded())
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    @ViewBuilder private var action: some View {
        if model.runPart?.kind == .warmUp {
            Button((reps?.reps ?? 1) > 1 ? "Start reps" : "Start run") { model.nextRunPart() }
                .buttonStyle(PrimaryButtonStyle(height: 38))
        } else if model.runPart == nil {
            Button("Finish") { Task { await model.finish() } }
                .buttonStyle(PrimaryButtonStyle(height: 38))
        } else {
            Button { model.nextRunPart() } label: {
                Image(systemName: "forward.end.fill").font(.system(size: pt(13), weight: .bold))
            }
            .buttonStyle(RoundButtonStyle())
            .accessibilityLabel("Next")
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// Shown once after the Effort sheet.
struct PackSummaryView: View {
    let summary: PackWorkoutModel.Summary
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: pt(4)) {
                HStack(spacing: pt(4)) {
                    Image(systemName: "checkmark")
                        .font(.system(size: pt(13), weight: .heavy))
                        .foregroundStyle(Theme.mint)
                    Text(summary.savedToHealth ? "Saved to Health" : "Session finished").role(.row)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, pt(4))
                HStack(spacing: pt(4)) {
                    StatCard(label: "Time", value: Format.clock(Int(summary.seconds)))
                    if let distance = summary.distance {
                        StatCard(label: "km", value: String(format: "%.2f", distance / 1000))
                    } else if let rounds = summary.rounds {
                        StatCard(label: "Rounds", value: rounds)
                    } else if let floors = summary.floors {
                        StatCard(label: "Floors", value: "\(floors)")
                    }
                }
                HStack(spacing: pt(4)) {
                    StatCard(label: "Avg bpm",
                             value: summary.averageHeartRate.map { "\(Int($0.rounded()))" } ?? "--", tint: Theme.red)
                    StatCard(label: "kcal", value: summary.energy.map { "\(Int($0.rounded()))" } ?? "--")
                }
                HStack(spacing: pt(4)) {
                    if let distance = summary.distance,
                       let pace = Format.pace(seconds: summary.seconds, meters: distance) {
                        StatCard(label: "/km", value: pace)
                    }
                    if let effort = summary.effort {
                        let band = EffortBand(effort)
                        StatCard(label: "Effort · \(band.word)", value: "\(effort)", tint: band.color)
                    }
                }
                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, pt(2))
            }
            .padding(.horizontal, Metrics.side)
            .padding(.top, Metrics.sheetTop)
            .padding(.bottom, Metrics.bottom)
        }
        .ignoresSafeArea()
        .topFade()
        .barTitle(summary.title, close: true)
    }
}
