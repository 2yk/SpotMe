import SwiftUI
import RepCoachCore

/// Builds or changes a pack: a cardio goal, a HIIT or core circuit, or a list of exercises. Saving puts it on the
/// day; a change shows on every day the pack is on. Editing the plan's run makes a copy of your own in its place.
struct PackEditor: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    /// The day it was opened from; nil from the library.
    let dayKey: String?
    let onClose: () -> Void
    @State private var pack: Pack
    /// The day keys it is on.
    @State private var onDays: Set<String> = []
    @State private var startDays: Set<String> = []
    private let original: Pack
    @State private var picking = false
    /// The exercise of a strength list whose numbers are open.
    @State private var expanded: String?
    @State private var confirmingDelete = false

    init(pack: Pack, dayKey: String?, onClose: @escaping () -> Void) {
        _pack = State(initialValue: pack)
        original = pack
        self.dayKey = dayKey
        self.onClose = onClose
    }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SpotFormGroup(title: "Name") {
                        SpotTextRow(prompt: "Name", text: $pack.name)
                    }
                    if WorkoutShelf.Category.choices(for: pack.kind).count > 1 {
                        SpotFormGroup(title: "Category",
                                      footnotes: ["Where Packs and All workouts on the watch list it."]) {
                            SpotMenuRow(title: "Listed under", selection: category,
                                        options: WorkoutShelf.Category.choices(for: pack.kind).map { (value: $0, title: $0.title) })
                        }
                    }
                    switch pack.kind {
                    case .cardio: cardio
                    case .intervals: circuit
                    case .strength: exercises
                    }
                    days
                    if today.planEdits.packs[pack.id] != nil {
                        SpotFormGroup(footnotes: ["It comes off every day. Sessions you've done stay in History."]) {
                            SpotActionRow(title: "Delete workout", color: Theme.pulse) { confirmingDelete = true }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 76)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            SpotSheetBar(title: title, trailing: "Save", trailingEnabled: canSave, onLeading: onClose, onTrailing: save)
        }
        .background(Theme.sheet)
        .sheetSurface()
        .onAppear(perform: readDays)
        .confirmationDialog("Delete \(pack.name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                today.editPlan { $0.deletePack(pack.id) }
                sync.sendContext()
                onClose()
            }
        }
        .sheet(isPresented: $picking) {
            ExercisePickerSheet(excluding: pack.kind == .strength ? Set((pack.items ?? []).map(\.exerciseId)) : [],
                                allowsOwn: pack.kind == .intervals, allowsNew: pack.kind == .strength, onPick: add)
        }
        #if DEBUG
        .task {
            if LaunchOptions.screen == "pack-picker" { picking = true }
            if LaunchOptions.screen == "pack-strength" { expanded = pack.items?.first?.exerciseId }
        }
        #endif
    }

    private var title: String {
        switch pack.kind {
        case .cardio: "Cardio"
        case .intervals: pack.intervals?.style.name ?? "Intervals"
        case .strength: "Strength pack"
        }
    }

    private var canSave: Bool {
        guard !pack.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return switch pack.kind {
        case .cardio: true
        case .intervals: !(pack.intervals?.moves.isEmpty ?? true)
        case .strength: !(pack.items?.isEmpty ?? true)
        }
    }

    /// Where it is listed. The kind's own default is stored as none, so that it follows the pack's name and activity.
    private var category: Binding<WorkoutShelf.Category> {
        Binding(
            get: { pack.shelf },
            set: { new in
                var plain = pack
                plain.category = nil
                pack.category = new == plain.shelf ? nil : new
            })
    }

    private func save() {
        var saved = pack
        saved.name = pack.name.trimmingCharacters(in: .whitespacesAndNewlines)
        // A built-in workout opened and saved as it was needs no copy of its own.
        if original.id.isEmpty, original.basedOn != nil, saved == original, onDays == startDays {
            onClose()
            return
        }
        today.editPlan { edits in
            var id = saved.id
            // A plan's pack that only moves between days stays the plan's.
            // Except a run: each day's has the same id, so moving one makes it a pack of the user's first, or the
            // other days would lose theirs.
            if saved != original || original.id.isEmpty || (original.id == Pack.runId && onDays != startDays) {
                // Exercises made here are the user's own from now on.
                for item in saved.items ?? [] where item.exerciseId.hasPrefix("custom-") {
                    if edits.custom[item.exerciseId] == nil { edits.custom[item.exerciseId] = item }
                }
                id = edits.savePack(saved, on: dayKey, planned: today.planPacks)
            }
            if onDays != startDays { edits.setDays(onDays, of: id, planned: today.planPacks) }
        }
        sync.sendContext()
        onClose()
    }

    // MARK: Days

    private func readDays() {
        guard startDays.isEmpty, onDays.isEmpty else { return }
        // Each day's run has the same id, so a run is on the day it was opened from.
        let held = original.id.isEmpty || original.id == Pack.runId
            ? dayKey.map { [$0] } ?? []
            : today.planEdits.days(holding: original.id, planned: today.planPacks)
        startDays = Set(held)
        onDays = startDays
    }

    private var daysFootnotes: [String] {
        if onDays.isEmpty { return ["Not on any day. It can still be started from All workouts on the watch."] }
        return pack.kind == .strength ? ["On a day, these exercises are part of that day's one workout."] : []
    }

    private var days: some View {
        SpotFormGroup(title: "Days", footnotes: daysFootnotes) {
            ForEach(today.plan.days) { day in
                SpotSwitchRow(title: day.title, isOn: Binding(
                    get: { onDays.contains(day.key) },
                    set: { on in if on { onDays.insert(day.key) } else { onDays.remove(day.key) } }))
            }
        }
    }

    // MARK: Cardio

    private enum Goal: Hashable {
        case none, time, distance
    }

    @ViewBuilder
    private var cardio: some View {
        let distance = pack.activity?.tracksDistance == true
        SpotFormGroup(footnotes: ["The watch taps you once when you reach the goal, and keeps recording."]) {
            SpotMenuRow(title: "Activity", selection: activity,
                        options: CardioActivity.allCases.map { (value: $0, title: $0.name) })
            SpotMenuRow(title: "Goal", selection: goal,
                        options: [(value: Goal.none, title: "None"), (value: .time, title: "Time")]
                            + (distance ? [(value: Goal.distance, title: "Distance")] : []))
            if pack.goalKm != nil {
                SpotStepperRow(title: "Distance", value: Binding(get: { pack.goalKm ?? 5 }, set: { pack.goalKm = $0 }),
                               range: 0.5...50, step: 0.5, text: { "\(Format.weight($0)) km" },
                               decrementLabel: "Shorter", incrementLabel: "Longer")
            } else if pack.goalMinutes != nil {
                SpotStepperRow(title: "Time", value: Binding(get: { pack.goalMinutes ?? 30 },
                                                             set: { pack.goalMinutes = $0 }),
                               range: 5...180, step: 5, text: { "\($0) min" },
                               decrementLabel: "Shorter", incrementLabel: "Longer")
            }
        }
        SpotFormGroup(title: "Note") {
            TextField("", text: Binding(get: { pack.note ?? "" }, set: { pack.note = $0.isEmpty ? nil : $0 }),
                      prompt: Text("Pace, heart rate, anything to remember").foregroundStyle(Theme.text3),
                      axis: .vertical)
                .font(PhoneFont.body)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(minHeight: 52)
        }
    }

    private var activity: Binding<CardioActivity> {
        Binding(
            get: { pack.activity ?? .outdoorRun },
            set: { new in
                // A pack still named after its activity follows the new one.
                if pack.name.isEmpty || pack.name == pack.activity?.name { pack.name = new.name }
                if !new.tracksDistance, pack.goalKm != nil {
                    pack.goalKm = nil
                    pack.goalMinutes = 30
                }
                pack.activity = new
            })
    }

    private var goal: Binding<Goal> {
        Binding(
            get: { pack.goalKm != nil ? .distance : pack.goalMinutes != nil ? .time : .none },
            set: { new in
                pack.goalMinutes = new == .time ? pack.goalMinutes ?? 30 : nil
                pack.goalKm = new == .distance ? pack.goalKm ?? 5 : nil
            })
    }

    // MARK: Circuit

    private var intervals: Binding<IntervalWorkout> {
        Binding(get: { pack.intervals ?? IntervalWorkout(style: .hiit) }, set: { pack.intervals = $0 })
    }

    @ViewBuilder
    private var circuit: some View {
        let workout = intervals.wrappedValue
        SpotFormGroup(title: "Moves", footnotes: workout.moves.isEmpty ? ["Add at least one move."] : []) {
            ForEach(Array(workout.moves.enumerated()), id: \.element.id) { index, move in
                moveRow(move, at: index)
            }
            SpotActionRow(title: "Add move", icon: "plus") { picking = true }
        }
        SpotFormGroup(title: "Rounds", footnotes: workout.moves.isEmpty
            ? [] : ["About \(IntervalSchedule.estimatedMinutes(workout)) minutes."]) {
            SpotStepperRow(title: "Rounds", value: intervals.rounds, range: 1...10, step: 1, text: { "\($0)" },
                           decrementLabel: "Fewer rounds", incrementLabel: "More rounds")
            SpotStepperRow(title: "Rest between moves", value: intervals.restSec, range: 0...120, step: 5,
                           text: { "\($0)s" }, decrementLabel: "Shorter", incrementLabel: "Longer")
            SpotStepperRow(title: "Rest between rounds", value: intervals.roundRestSec, range: 0...300, step: 15,
                           text: { "\($0)s" }, decrementLabel: "Shorter", incrementLabel: "Longer")
        }
    }

    private func moveRow(_ move: IntervalWorkout.Move, at index: Int) -> some View {
        HStack(spacing: 8) {
            if let figure = move.exerciseId.flatMap({ ExerciseFigure.of(exerciseId: $0) }) {
                FigureView(exercise: figure, yaw: figure.figure.openingYaw, size: 44, moving: false)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(move.name).font(PhoneFont.headline).lineLimit(2)
                Text(move.amount).font(PhoneFont.sub).foregroundStyle(Theme.text2).monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            SpotStepper(decrementLabel: "Less", incrementLabel: "More",
                        canDecrement: (move.workSec ?? 6) > 5 && (move.reps ?? 2) > 1,
                        canIncrement: (move.workSec ?? 0) < 600 && (move.reps ?? 0) < 100,
                        decrement: { step(index, -1) }, increment: { step(index, 1) })
            Menu {
                Button(move.workSec == nil ? "Time it" : "Count reps",
                       systemImage: move.workSec == nil ? "timer" : "number") {
                    update(index) { move in
                        if move.workSec == nil {
                            move.workSec = 30
                            move.reps = nil
                        } else {
                            move.reps = 12
                            move.workSec = nil
                        }
                    }
                }
                Button(move.perSide == true ? "Not per side" : "Each side", systemImage: "arrow.left.arrow.right") {
                    update(index) { $0.perSide = $0.perSide == true ? nil : true }
                }
                if index > 0 {
                    Button("Move up", systemImage: "arrow.up") { intervals.wrappedValue.moves.swapAt(index, index - 1) }
                }
                if index < intervals.wrappedValue.moves.count - 1 {
                    Button("Move down", systemImage: "arrow.down") {
                        intervals.wrappedValue.moves.swapAt(index, index + 1)
                    }
                }
                Button("Remove", systemImage: "minus.circle", role: .destructive) {
                    intervals.wrappedValue.moves.remove(at: index)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.text2)
                    .frame(width: 32, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(move.name)")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .frame(minHeight: 60)
    }

    /// Five seconds for a timed move, one rep for a counted one.
    private func step(_ index: Int, _ direction: Int) {
        update(index) { move in
            if let seconds = move.workSec { move.workSec = max(5, seconds + 5 * direction) }
            if let reps = move.reps { move.reps = max(1, reps + direction) }
        }
    }

    private func update(_ index: Int, _ change: (inout IntervalWorkout.Move) -> Void) {
        guard intervals.wrappedValue.moves.indices.contains(index) else { return }
        change(&intervals.wrappedValue.moves[index])
    }

    // MARK: Strength list

    @ViewBuilder
    private var exercises: some View {
        let items = pack.items ?? []
        SpotFormGroup(title: "Exercises", footnotes: [items.isEmpty
            ? "Add at least one exercise."
            : "An exercise keeps one history wherever it is done."]) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                itemRow(item)
                if expanded == item.exerciseId { numbers(item, at: index) }
            }
            SpotActionRow(title: "Add exercise", icon: "plus") { picking = true }
        }
    }

    private func itemRow(_ item: PlanItem) -> some View {
        let open = expanded == item.exerciseId
        return Button {
            withAnimation(.snappy) { expanded = open ? nil : item.exerciseId }
        } label: {
            HStack(spacing: 10) {
                RowFigure(item: item)
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.name).font(PhoneFont.headline).foregroundStyle(.white).lineLimit(2)
                    Text(item.planLine()).font(PhoneFont.sub).foregroundStyle(Theme.text2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: open ? "chevron.up" : "chevron.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.text2)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
    }

    @ViewBuilder
    private func numbers(_ item: PlanItem, at index: Int) -> some View {
        if item.kind != .checklist {
            SpotStepperRow(title: "Sets", value: number(index, \.sets, 3), range: 1...10, step: 1, text: { "\($0)" },
                           decrementLabel: "Fewer sets", incrementLabel: "More sets")
        }
        if item.kind == .timed {
            SpotStepperRow(title: "Seconds, low", value: number(index, \.secMin, 30),
                           range: 5...max(5, item.secMax ?? 600), step: 5, text: { "\($0)" })
            SpotStepperRow(title: "Seconds, high", value: number(index, \.secMax, 45),
                           range: max(5, item.secMin ?? 5)...600, step: 5, text: { "\($0)" })
        } else if item.kind == .weighted || item.kind == .reps {
            SpotStepperRow(title: "Reps, low", value: number(index, \.repMin, 8),
                           range: 1...max(1, item.repMax ?? 50), step: 1, text: { "\($0)" })
            SpotStepperRow(title: "Reps, high", value: number(index, \.repMax, 12),
                           range: max(1, item.repMin ?? 1)...50, step: 1, text: { "\($0)" })
        }
        if item.kind != .checklist {
            SpotStepperRow(title: "Rest", value: number(index, \.restSec, 90), range: 15...600, step: 15,
                           text: { Format.clock($0) }, decrementLabel: "Shorter", incrementLabel: "Longer")
        }
        if index > 0 {
            SpotActionRow(title: "Move up", icon: "arrow.up") { pack.items?.swapAt(index, index - 1) }
        }
        SpotActionRow(title: "Remove \(item.name)", color: Theme.pulse) {
            expanded = nil
            pack.items?.remove(at: index)
        }
    }

    private func number(_ index: Int, _ key: WritableKeyPath<PlanItem, Int?>, _ fallback: Int) -> Binding<Int> {
        Binding(
            get: { pack.items.flatMap { $0.indices.contains(index) ? $0[index][keyPath: key] : nil } ?? fallback },
            set: { value in
                guard pack.items?.indices.contains(index) == true else { return }
                pack.items?[index][keyPath: key] = value
            })
    }

    // MARK: Adding

    private func add(_ pick: ExercisePickerSheet.Pick) {
        switch pick {
        case .new(let name, let kind):
            let taken = Set(today.library.map(\.exerciseId) + (pack.items ?? []).map(\.exerciseId))
                .union((try? today.history.loggedExerciseIds()) ?? [])
            let item = PlanItem(name: name, exerciseId: PlanEdits.newExerciseId(name: name, taken: taken),
                                group: "Exercises", kind: kind, increment: kind == .weighted ? 2.5 : nil)
            pack.items = (pack.items ?? []) + [prescribed(item)]
        case .named(let name):
            intervals.wrappedValue.moves.append(move(name: name, item: nil))
        case .exercise(let item):
            if pack.kind == .intervals {
                intervals.wrappedValue.moves.append(move(name: item.name, item: item))
            } else {
                pack.items = (pack.items ?? []) + [prescribed(item)]
            }
        }
    }

    /// HIIT moves start timed; core moves start counted unless the exercise is a hold.
    private func move(name: String, item: PlanItem?) -> IntervalWorkout.Move {
        let timed = intervals.wrappedValue.style == .hiit || item?.kind == .timed
        return IntervalWorkout.Move(exerciseId: item?.exerciseId, name: name, workSec: timed ? 30 : nil,
                                    reps: timed ? nil : 12, perSide: item?.perSide == true ? true : nil)
    }

    /// An exercise with whatever the plan hasn't already said about it.
    private func prescribed(_ item: PlanItem) -> PlanItem {
        var item = item
        item.group = "Exercises"
        item.note = nil
        item.sets = item.sets ?? 3
        item.restSec = item.restSec ?? 90
        if item.kind == .timed {
            item.secMin = item.secMin ?? 30
            item.secMax = item.secMax ?? 45
        } else {
            item.repMin = item.repMin ?? 8
            item.repMax = item.repMax ?? 12
        }
        if item.kind == .weighted { item.sessionsAtTopToProgress = item.sessionsAtTopToProgress ?? 1 }
        return item
    }
}
