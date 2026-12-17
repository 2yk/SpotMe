import SwiftUI
import RepCoachCore

/// The watch home: the day's sessions, one at a time. The one the day has reached has the button to start (or
/// continue) it, whether it is a list of exercises, a run or a circuit; under it what it holds, then the day's
/// other sessions. Each is its own workout. In a list, tapping an item does it now; the workout then carries on
/// through the rest by itself.
struct TodayView: View {
    @Environment(TodayModel.self) private var today
    @Environment(WorkoutModel.self) private var workout
    @Environment(PackWorkoutModel.self) private var packs
    @State private var path: [Route] = []
    @State private var choosingOther = false
    /// A pack was tapped while the gym workout is still running: the gym's name.
    @State private var finishFirst: String?
    @State private var choosingDay = false
    @State private var confirmingFinish = false
    @State private var confirmingDiscard = false
    /// The open row being swapped (from its swipe action).
    @State private var swapping: PlanItem?
    /// Outdoor or Indoor, when picked for the run about to start.
    @State private var runPlace: CardioActivity?

    enum Route: Hashable {
        case workout
        /// A cardio or interval pack.
        case pack
        #if DEBUG
        /// Screenshots of the complication.
        case complications
        #endif
    }

    /// Scroll target for the buttons at the end of the list.
    static let endOfList = "end-of-list"
    /// Scroll target for the day and its button.
    private static let top = "top-of-list"

    var body: some View {
        @Bindable var workout = workout
        @Bindable var packs = packs
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                list
                    // Another session took the screen, from a row further down or by finishing one: back to its button.
                    .onChange(of: shownSessionId) {
                        runPlace = nil
                        proxy.scrollTo(Self.top, anchor: .bottom)
                    }
                    #if DEBUG
                    .task { await ScreenScript.scroll(proxy, today: today) }
                    #endif
            }
            .barTitle(barCount, titleColor, root: true)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .workout:
                    WorkoutPager(onList: { path.removeAll() })
                        .navigationBarBackButtonHidden(true)
                case .pack:
                    PackScreen(onList: { path.removeAll() })
                #if DEBUG
                case .complications:
                    ComplicationGallery()
                #endif
                }
            }
            .onOpenURL { open($0) }
            .onChange(of: StartRequests.shared.pending, initial: true) { _, pending in
                guard pending else { return }
                StartRequests.shared.pending = false
                if let url = URL(string: "spotme://start") { open(url, askedFor: true) }
            }
            // Another day picked, or midnight: a workout step from the old day no longer applies.
            .onChange(of: today.dayKey) { workout.reconcile() }
            // A pack finished or discarded, or its ready screen left: back to Today.
            .onChange(of: packs.pack == nil) { _, gone in
                if gone { path.removeAll { $0 == .pack } }
            }
            .onChange(of: path) { _, path in
                if path.isEmpty { packs.close() }
            }
            // A relaunch in the middle of a run: HealthKit hands the workout back after Today is up.
            .onChange(of: workout.health.state, initial: true) { _, _ in
                if packs.restore() { path = [.pack] }
            }
            .sheet(isPresented: $choosingOther) {
                AllWorkoutsSheet { pack in
                    choosingOther = false
                    start(pack)
                }
            }
            .sheet(item: $packs.effortPrompt, onDismiss: { packs.effortClosed() }) { prompt in
                EffortView(initial: prompt.initial) { packs.saveEffort($0) }
            }
            .sheet(item: $packs.summary) { summary in
                PackSummaryView(summary: summary)
            }
            .alert("Finish \(finishFirst ?? "it") first", isPresented: finishFirstShown) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("One workout records at a time.")
            }
            .sheet(isPresented: $choosingDay) {
                DayPickerView()
            }
            .sheet(item: $workout.effortPrompt, onDismiss: { workout.effortClosed() }) { prompt in
                EffortView(initial: prompt.initial) { workout.saveEffort($0) }
            }
            .sheet(item: $workout.summary) { summary in
                WorkoutSummaryView(summary: summary)
            }
            .sheet(item: $swapping) { item in
                SwapSheet(item: item) { choice in
                    swapping = nil
                    workout.swap(item, to: choice)
                }
            }
            .sheet(isPresented: $confirmingFinish) { EndWorkoutSheet() }
            .sheet(isPresented: $confirmingDiscard) { EndWorkoutSheet(startsDiscarding: true) }
        }
        // On the stack, not its root: Start workout pushes the workout screen before this can fire.
        .sheet(isPresented: startProblemShown) { HealthAlertSheet(message: workout.startProblem ?? "") }
        .sheet(isPresented: packProblemShown) { HealthAlertSheet(message: packs.startProblem ?? "") }
        #if DEBUG
        .task {
            ScreenScript.run(today: today, workout: workout, path: $path, choosingDay: $choosingDay,
                             confirmingFinish: $confirmingFinish, confirmingDiscard: $confirmingDiscard,
                             swapping: $swapping, open: { open($0) })
            ScreenScript.runPack(today: today, workout: workout, packs: packs, path: $path,
                                 choosingOther: $choosingOther)
        }
        #endif
    }

    private var list: some View {
        List {
            // The day, the live strip and the one big button are one block, 6 pt between them.
            VStack(spacing: pt(6)) {
                if today.isOffDay {
                    Button { leaveList { today.selectPack(nil) } } label: {
                        HStack(spacing: pt(4)) {
                            Image(systemName: "chevron.left").font(.system(size: pt(11), weight: .bold))
                            Text("All of \(weekdayName)").role(.eyebrow, Theme.text2)
                        }
                        .frame(maxWidth: .infinity, minHeight: pt(24), alignment: .leading)
                        .padding(.horizontal, pt(6))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if let activity {
                    activityHeader(activity)
                } else if today.isDayDone {
                    DayLine(day: planDay, isDeload: today.isDeload) { leaveList { choosingDay = true } }
                    AllDoneCard(title: "Day done", detail: "\(planDay.headline) · \(today.packs.count) workouts",
                                onFinish: nil)
                } else if workout.isDayFinished {
                    // Finished: the day, how it went, and what is left to do again.
                    DayLine(day: today.day, isDeload: today.isDeload) { leaveList { choosingDay = true } }
                    FinishedCard(detail: finishedDetail) { workout.summary = workout.finishedSummary() }
                    if !openItems.isEmpty {
                        StartAgainButton(left: openItems.count) {
                            workout.startAgain()
                            path = [.workout]
                        }
                    }
                } else if today.queue.isComplete {
                    AllDoneCard(title: "All \(today.queue.totalCount) done", detail: listDoneDetail,
                                onFinish: workout.canFinish ? { Task { await workout.finishWorkout() } } : nil)
                } else {
                    if workout.health.isActive {
                        RunningHeader(day: today.day, isDeload: today.isDeload, paused: workout.isPaused) {
                            leaveList { choosingDay = true }
                        }
                    } else {
                        DayHeader(day: today.day, isDeload: today.isDeload) { leaveList { choosingDay = true } }
                    }
                    if !isRestDay {
                        StartButton(started: workout.hasStarted, paused: workout.isPaused, next: workout.currentName) {
                            workout.startOrContinue()
                            path = [.workout]
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(rowInsets(top: Metrics.rootTop, bottom: pt(-1.5)))
            .id(Self.top)

            // Any other workout, whatever the day: right under the day's button, not at the foot of its list.
            Button { choosingOther = true } label: {
                HStack(spacing: pt(5)) {
                    Image(systemName: "square.grid.2x2.fill").font(.system(size: pt(11), weight: .semibold))
                    Text("All workouts")
                }
            }
            .buttonStyle(TextButtonStyle())
            .listRowBackground(Color.clear)
            .listRowInsets(rowInsets(top: pt(2)))

            if let activity {
                activityRows(activity)
            }
            if showsItems, workout.isDayFinished, !openItems.isEmpty {
                eyebrow("Not done")
            }
            ForEach(showsItems ? openItems : []) { item in
                Button {
                    // On a finished day a tap on an open row is Start again, starting on that row.
                    if workout.isDayFinished { workout.startAgain(opening: item) } else { workout.open(item) }
                    path = [.workout]
                } label: {
                    ItemRow(item: item, showsWeight: !workout.isDayFinished)
                }
                .buttonStyle(RowButtonStyle())
                .listRowBackground(Color.clear)
                .listRowInsets(rowInsets())
                .swipeActions(edge: .trailing) {
                    if today.canSwap(item) {
                        Button { swapping = item } label: {
                            Label("Swap", systemImage: "arrow.left.arrow.right")
                        }
                        .tint(Theme.ice)
                    }
                    if item.kind == .checklist {
                        Button { withAnimation(.snappy) { workout.tickOff(item) } } label: {
                            Label("Done", systemImage: "checkmark")
                        }
                        .tint(Theme.mint)
                    }
                    Button { withAnimation { workout.skip(item) } } label: {
                        Label("Skip today", systemImage: "forward.fill")
                    }
                    .tint(Theme.ember)
                }
            }

            if showsItems, !today.queue.finished.isEmpty {
                eyebrow("Done")
                ForEach(today.queue.finished) { item in
                    // A row skipped for the day says "tap to do it": a tap opens it again and starts it.
                    Button {
                        guard today.status(of: item).isSkipped else { return }
                        workout.reopen(item)
                        if workout.isDayFinished { workout.startAgain(opening: item) } else { workout.open(item) }
                        path = [.workout]
                    } label: {
                        ItemRow(item: item)
                    }
                    .buttonStyle(RowButtonStyle())
                        .listRowBackground(Color.clear)
                        .listRowInsets(rowInsets())
                        .swipeActions(edge: .trailing) {
                            Button { withAnimation { workout.reopen(item) } } label: {
                                Label("Reopen", systemImage: "arrow.uturn.backward")
                            }
                            .tint(Theme.ice)
                        }
                }
            }

            if !today.isOffDay {
                if !otherSessions.isEmpty {
                    eyebrow(today.isDayDone ? "Today" : "Also today")
                    ForEach(otherSessions) { pack in
                        packRow(pack)
                            .listRowBackground(Color.clear)
                            .listRowInsets(rowInsets())
                    }
                }
            }

            if showsEnding {
                VStack(spacing: pt(2)) {
                    if workout.canFinish, !today.queue.isComplete {
                        Button("Finish workout", action: askToFinish)
                            .buttonStyle(NeutralButtonStyle(height: 40, font: .row))
                    }
                    if workout.canDiscard {
                        Button { confirmingDiscard = true } label: {
                            HStack(spacing: pt(5)) {
                                Image(systemName: "trash").font(.system(size: pt(12), weight: .semibold))
                                Text("Discard workout")
                            }
                        }
                        .buttonStyle(TextButtonStyle(color: Theme.red))
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(rowInsets(top: pt(8), bottom: Metrics.bottom))
                .id(Self.endOfList)
            }
        }
        .listStyle(.plain)
        // Rows are as tall as their content: the list's own minimum would leave holes round short ones.
        .environment(\.defaultMinListRowHeight, 1)
        // The design lays Today out from the whole screen; the list runs under the bar and off the bottom edge.
        .ignoresSafeArea()
        .topFade()
    }

    /// "Monday".
    private var weekdayName: String { today.day.title }

    /// The run or circuit on show: one recording, else the one that has the day's button.
    private var activity: Pack? {
        if packs.isRunning { return packs.pack }
        return today.isOffDay || today.isDayDone ? nil : today.activityPack
    }

    /// The session on show, which the rows below the list leave out.
    private var shownSessionId: String? {
        if let activity { return activity.id }
        return today.isDayDone ? nil : today.packId ?? Pack.mainId
    }

    /// The day's other sessions, in its order.
    private var otherSessions: [Pack] { today.packs.filter { $0.id != shownSessionId } }

    /// Today shows a list's exercises.
    private var showsItems: Bool { activity == nil && !today.isDayDone }

    /// Finish and Discard belong to the list of exercises on show.
    private var showsEnding: Bool { showsItems && (workout.canFinish || workout.canDiscard) }

    /// Whether the day has several sessions. The bar counts them over a run, a circuit or a finished day, and
    /// exercises over a list.
    private var hasSessions: Bool { today.packs.count > 1 && !today.isOffDay }

    private var sessionsDone: Int { today.packs.count { today.donePacks.contains($0.id) } }

    private var barCount: String {
        hasSessions && !showsItems
            ? "\(sessionsDone)/\(today.packs.count)" : "\(today.queue.doneCount)/\(today.queue.totalCount)"
    }

    /// "Weights A · 48 min", once everything in the list is done.
    private var listDoneDetail: String {
        guard let session = today.session else { return today.day.headline }
        return "\(today.day.headline) · \(Int(Date.now.timeIntervalSince(session.date) / 60)) min"
    }

    /// Under a run's or circuit's name: what follows it, else the day's workout.
    private func sessionSubtitle(_ pack: Pack) -> String {
        if today.donePacks.contains(pack.id), !packs.isRunning { return "Done today" }
        guard let index = today.packs.firstIndex(where: { $0.id == pack.id }),
              let after = today.packs.dropFirst(index + 1).first(where: { !today.donePacks.contains($0.id) })
        else { return planDay.headline }
        return "Then \(after.name)"
    }

    /// The day as the plan has it, whichever session is on show.
    private var planDay: PlanDay { today.editedPlan.days.first { $0.key == today.dayKey } ?? today.day }

    private func packRow(_ pack: Pack) -> some View {
        Button { choose(pack) } label: {
            PackRow(pack: pack, done: today.donePacks.contains(pack.id))
        }
        .buttonStyle(RowButtonStyle())
    }

    /// A run or circuit as the day's session: its name, and the same button a list of exercises has.
    @ViewBuilder
    private func activityHeader(_ pack: Pack) -> some View {
        if packs.isRunning, workout.health.isActive {
            RunningHeader(day: planDay, title: packs.pack?.name, isDeload: today.isDeload, paused: packs.isPaused) {
                leaveList { choosingDay = true }
            }
        } else {
            DayHeader(day: planDay, title: pack.name, subtitle: sessionSubtitle(pack),
                      isDeload: today.isDeload) { leaveList { choosingDay = true } }
        }
        if packs.isRunning {
            StartButton(started: true, paused: packs.isPaused, next: pack.name) { path = [.pack] }
        } else {
            StartButton(started: false, paused: false, next: nil) { startActivity(pack) }
            if pack.activity?.isRun == true {
                RunPlacePicker(selection: runPlace ?? pack.activity) { runPlace = $0 }
            }
        }
    }

    /// What the run or circuit holds, where a list has its exercises.
    @ViewBuilder
    private func activityRows(_ pack: Pack) -> some View {
        if let moves = pack.intervals?.moves {
            Text(pack.summary)
                .role(.detail, Theme.text2)
                .padding(.horizontal, pt(4))
                .frame(maxWidth: .infinity, alignment: .leading)
                .listRowBackground(Color.clear)
                .listRowInsets(rowInsets(top: pt(4)))
            ForEach(moves) { move in
                MoveRow(move: move)
                    .listRowBackground(Color.clear)
                    .listRowInsets(rowInsets())
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                // An interval run has no target: the plan's instructions say it all.
                if pack.goalKm != nil || pack.goalMinutes != nil || pack.note == nil {
                    Text(pack.goalText).role(.row)
                }
                if let note = pack.note {
                    Text(note)
                        .role(.small.weight(.medium), Theme.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(EdgeInsets(top: pt(6), leading: pt(10), bottom: pt(7), trailing: pt(10)))
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface()
            .accessibilityElement(children: .combine)
            .listRowBackground(Color.clear)
            .listRowInsets(rowInsets())
        }
    }

    /// Off the session on show, to another one or another day; not while its workout records.
    private func leaveList(_ leave: () -> Void) {
        if packs.isRunning {
            finishFirst = packs.pack?.name
        } else if let list = today.listPack, workout.health.isActive {
            finishFirst = list.name
        } else {
            leave()
        }
    }

    /// One Health workout at a time: says what has to be finished first, if anything is recording.
    private func isRecording() -> Bool {
        guard workout.health.isActive || packs.isRunning else { return false }
        finishFirst = packs.pack?.name ?? today.listPack?.name ?? today.day.headline
        return true
    }

    /// A session tapped in the day's list: it takes the day's button.
    private func choose(_ pack: Pack) {
        guard !isRecording() else { return }
        today.selectPack(pack.id)
        workout.reconcile()
    }

    /// Start, for a run or circuit of the day.
    private func startActivity(_ pack: Pack) {
        guard !isRecording() else { return }
        packs.open(pack)
        if pack.activity?.isRun == true, let runPlace { packs.activity = runPlace }
        packs.start()
        path = [.pack]
    }

    /// Picked from All workouts: a list takes Today's place, anything else opens its ready screen.
    private func start(_ pack: Pack) {
        guard !isRecording() else { return }
        if pack.kind == .strength {
            // By its id even for the day's own list: with nothing picked, Today would show the day's run first.
            today.selectPack(pack.id)
            workout.reconcile()
        } else {
            packs.open(pack)
            path = [.pack]
        }
    }

    private var finishFirstShown: Binding<Bool> {
        Binding(get: { finishFirst != nil }, set: { if !$0 { finishFirst = nil } })
    }

    private var packProblemShown: Binding<Bool> {
        Binding(get: { packs.startProblem != nil }, set: { if !$0 { packs.startProblem = nil } })
    }

    /// NOT DONE, DONE.
    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .role(.eyebrow, Theme.text3)
            .padding(EdgeInsets(top: pt(10), leading: pt(4), bottom: pt(0), trailing: 0))
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowBackground(Color.clear)
            .listRowInsets(rowInsets())
    }

    /// Volt; amber while paused; mint once the day is finished.
    private var titleColor: Color {
        if workout.isPaused { return Theme.amber }
        let finished = hasSessions && !showsItems ? sessionsDone == today.packs.count : workout.isDayFinished
        return finished ? Theme.mint : Theme.volt
    }

    /// The Finished card's second line: "48 min · Hard 7", or "48 min · 342 kcal" without an effort.
    private var finishedDetail: String {
        guard let summary = workout.finishedSummary() else { return "" }
        var parts: [String] = []
        if let seconds = summary.duration { parts.append("\(max(1, Int((seconds / 60).rounded()))) min") }
        if let effort = summary.effort {
            parts.append("\(EffortBand(effort).word) \(effort)")
        } else if let kcal = summary.energy {
            parts.append("\(Int(kcal.rounded())) kcal")
        }
        return parts.joined(separator: " · ")
    }

    /// The list adds some room between rows of its own, so the insets are small: rows come out 4 pt apart.
    private func rowInsets(top: CGFloat = pt(-1.5), bottom: CGFloat = pt(-1.5)) -> EdgeInsets {
        EdgeInsets(top: top, leading: Metrics.side, bottom: bottom, trailing: Metrics.side)
    }

    /// Nothing to train today: the day's items are all tick-offs and notes (Saturday).
    private var isRestDay: Bool {
        !today.day.items.contains { $0.kind != .checklist }
    }

    /// Everything still to do, in plan order.
    private var openItems: [PlanItem] {
        today.day.items.filter { !today.status(of: $0).isFinished }
    }

    private func askToFinish() {
        path.removeAll()
        confirmingFinish = true
    }

    /// Complication taps: spotme://start opens SpotMe where things are; spotme://today just opens today. It never
    /// starts a second session: a workout under way (a rest, a break or paused included) is picked up on the
    /// screen it was on, a finished day opens Today's Finished state, and only a day with nothing started
    /// starts. A run or circuit that is next is only put on screen: a tap on the face must not start a recording
    /// that wasn't meant. `askedFor` is the iPhone's Start button, which names the session and does start it.
    private func open(_ url: URL, askedFor: Bool = false) {
        guard url.scheme == "spotme" else { return }
        // A run or a circuit under way is what there is to return to.
        if packs.isRunning {
            path = [.pack]
            return
        }
        path.removeAll()
        // The complication and the phone go to the day's next session, not to a list picked before.
        if url.host == "start", !workout.health.isActive { today.selectPack(nil) }
        let running = workout.isRunning
        // A workout under way stays on its own day; going to today's would drop its screen.
        if !running { today.showToday() }
        if url.host == "start", !running, let next = today.activityPack {
            if askedFor { startActivity(next) }
            return
        }
        switch OpenFromOutside.decide(isRunning: running, isFinished: workout.isDayFinished,
                                      isComplete: today.queue.isComplete, wantsStart: url.host == "start") {
        case .continueWorkout, .startToday:
            workout.startOrContinue()
            path = [.workout]
        case .showToday:
            break
        }
    }

    private var startProblemShown: Binding<Bool> {
        Binding(get: { workout.startProblem != nil }, set: { if !$0 { workout.startProblem = nil } })
    }
}

/// The day as one line, "WEDNESDAY · PUSH A", with the chevron that opens the days.
private struct DayLine: View {
    let day: PlanDay
    var title: String?
    let isDeload: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: pt(3)) {
                Text("\(day.title) · \(title ?? day.headline)").role(.eyebrow, Theme.volt).lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: pt(9), weight: .bold))
                    .foregroundStyle(Theme.text3)
                if isDeload {
                    Text("Deload")
                        .role(.eyebrow, .black)
                        .padding(.horizontal, pt(5))
                        .padding(.vertical, pt(1))
                        .background(Capsule().fill(Theme.ember))
                }
            }
            .padding(.horizontal, pt(6))
            .frame(maxWidth: .infinity, minHeight: pt(30), alignment: .leading)
            .padding(.vertical, pt(-9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Once the day is finished: how long it took and how hard it was. A tap opens the summary.
private struct FinishedCard: View {
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: pt(7)) {
                Image(systemName: "checkmark")
                    .font(.system(size: pt(15), weight: .heavy))
                    .foregroundStyle(Theme.mint)
                    .frame(width: pt(26), height: pt(26))
                    .background(Circle().fill(Theme.mint.opacity(0.16)))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Finished").role(.row)
                    Text(detail).role(.detail, Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: pt(7), leading: pt(10), bottom: pt(8), trailing: pt(10)))
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface(radius: 17)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel("Finished, \(detail)")
        .accessibilityHint("Shows the summary")
    }
}

/// After a Finish with items left: the same session carries on with them.
private struct StartAgainButton: View {
    let left: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text("Start again")
                Text("\(left) left").role(.detail.weight(.bold), Theme.text2)
            }
        }
        .buttonStyle(NeutralButtonStyle(height: 54))
    }
}

/// The one big button: Start workout, or Continue with what's next.
private struct StartButton: View {
    let started: Bool
    let paused: Bool
    let next: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if started {
                VStack(spacing: 0) {
                    Text("Continue")
                    if let next {
                        Text(paused ? "Paused · \(next)" : next)
                            .role(.small.weight(.bold), .black.opacity(0.66))
                            .lineLimit(paused ? 2 : 1)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: pt(160))
                    }
                }
            } else {
                HStack(spacing: pt(6)) {
                    Image(systemName: "play.fill").font(.system(size: pt(13)))
                    Text("Start workout")
                }
            }
        }
        .buttonStyle(PrimaryButtonStyle(tint: paused ? Theme.amber : Theme.volt, height: started ? 54 : 48))
    }
}

/// Before the workout: the day, its name and what it trains.
private struct DayHeader: View {
    let day: PlanDay
    /// A run's or circuit's name and the day's workout, in place of the day's own two lines.
    var title: String?
    var subtitle: String?
    let isDeload: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: pt(3)) {
                    Text(day.title).role(.eyebrow, Theme.volt)
                    Image(systemName: "chevron.down")
                        .font(.system(size: pt(9), weight: .bold))
                        .foregroundStyle(Theme.text3)
                    if isDeload {
                        Text("Deload")
                            .role(.eyebrow, .black)
                            .padding(.horizontal, pt(5))
                            .padding(.vertical, pt(1))
                            .background(Capsule().fill(Theme.ember))
                    }
                }
                Text(title ?? day.headline).role(.titleXL).lineLimit(title == nil ? day.headlineLines : 2)
                    .minimumScaleFactor(0.6)
                Text(subtitle ?? day.subtitle)
                    .role(.detail, Theme.text2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, pt(6))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

/// While the Health workout runs: the day as one line, then heart rate and time.
private struct RunningHeader: View {
    @Environment(HealthWorkout.self) private var health
    let day: PlanDay
    /// A run's or circuit's name, while it is what records.
    var title: String?
    let isDeload: Bool
    let paused: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: pt(4)) {
            DayLine(day: day, title: title, isDeload: isDeload, action: action)
            HStack(alignment: .firstTextBaseline, spacing: pt(3)) {
                Image(systemName: "heart.fill")
                    .font(.system(size: pt(13), weight: .bold))
                    .foregroundStyle(Theme.red)
                Text(health.heartRate.map { "\(Int($0.rounded()))" } ?? "--").role(.titleXL)
                Text(paused ? "Paused" : "bpm").role(.eyebrow, paused ? Theme.amber : Theme.text3)
                Spacer(minLength: pt(4))
                ElapsedTime(size: 20)
            }
            .padding(.horizontal, pt(6))
        }
    }
}

/// Everything is done: Finish workout while the session is still open.
private struct AllDoneCard: View {
    let title: String
    let detail: String
    /// Offered once everything is done, while the session is still open.
    let onFinish: (() -> Void)?

    var body: some View {
        VStack(spacing: pt(3)) {
            Image(systemName: "checkmark")
                .font(.system(size: pt(24), weight: .heavy))
                .foregroundStyle(Theme.mint)
                .frame(width: pt(44), height: pt(44))
                .background(Circle().fill(Theme.mint.opacity(0.16)))
            Text(title).role(.titleXL)
            Text(detail).role(.detail, Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
            if let onFinish {
                Button("Finish workout", action: onFinish)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, pt(5))
            }
        }
        .frame(maxWidth: .infinity)
    }
}
