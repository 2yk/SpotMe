import SwiftUI
import RepCoachCore

/// One workout of the library, with the motion of every exercise in it: its figure, name and numbers; tap one to see
/// it move. Edit changes it (the plan's own lists are changed in Plan), Remove takes it out of the library.
struct WorkoutDetailScreen: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    @Environment(\.dismiss) private var dismiss
    let libraryId: String
    let onEdit: (WorkoutShelf.Entry) -> Void
    /// Opens the Plan tab, on the day `today.planFocus` names.
    let onShowPlan: () -> Void
    @State private var motion: Motion?
    @State private var confirmingRemove = false

    private var found: (category: WorkoutShelf.Category, entry: WorkoutShelf.Entry)? {
        for shelf in today.shelves {
            if let entry = shelf.entries.first(where: { $0.libraryId == libraryId }) { return (shelf.category, entry) }
        }
        return nil
    }

    var body: some View {
        Group {
            if let (category, entry) = found {
                content(entry, category)
                    .navigationTitle(entry.pack.name)
                    .navigationBarTitleDisplayMode(.inline)
            } else {
                // Taken out while it was open.
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .sheet(item: $motion) { MotionSheet(motion: $0) }
    }

    private func content(_ entry: WorkoutShelf.Entry, _ category: WorkoutShelf.Category) -> some View {
        let pack = entry.pack
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header(entry, category)
                actions(entry)
                switch pack.kind {
                case .strength: exercises(pack)
                case .intervals: moves(pack)
                case .cardio: parts(pack)
                }
                remove(entry)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .voltWash()
        .confirmationDialog(removeTitle(entry), isPresented: $confirmingRemove, titleVisibility: .visible) {
            Button(entry.isBuiltIn ? "Remove" : "Delete", role: .destructive) {
                today.editPlan { $0.removeWorkout(entry) }
                sync.sendContext()
                dismiss()
            }
        } message: {
            Text(today.removeNote(entry))
        }
    }

    // MARK: Parts of the page

    private func header(_ entry: WorkoutShelf.Entry, _ category: WorkoutShelf.Category) -> some View {
        let pack = entry.pack
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                PackIcon(pack: pack, category: category)
                VStack(alignment: .leading, spacing: 0) {
                    Text(category.title).depthEyebrow(category.tint)
                    Text(pack.summary).font(PhoneFont.headline).foregroundStyle(.white)
                }
            }
            if let note = pack.note, !entry.libraryId.hasPrefix("day.") {
                Text(note).font(PhoneFont.sub).foregroundStyle(Theme.text2)
            }
            Text(daysLine(entry)).font(PhoneFont.sub).foregroundStyle(Theme.text2)
            if entry.replaces != nil {
                Text("Your version. The original is one tap away under Reset.")
                    .font(PhoneFont.foot).foregroundStyle(Theme.text3)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
    }

    private func actions(_ entry: WorkoutShelf.Entry) -> some View {
        SpotFormGroup(footnotes: entry.libraryId.hasPrefix("day.")
                      ? ["This is the plan's workout for its day. Its exercises, sets and reps are changed in Plan."] : []) {
            if let key = planDay(of: entry) {
                SpotActionRow(title: "Edit in Plan", icon: "pencil") { today.planFocus = key; onShowPlan() }
            } else {
                SpotActionRow(title: "Edit workout", icon: "pencil") { onEdit(entry) }
            }
            if entry.replaces != nil {
                SpotActionRow(title: "Reset to the original", icon: "arrow.uturn.backward") {
                    today.editPlan { $0.revertWorkout(entry, planned: today.planPacks) }
                    sync.sendContext()
                }
            }
        }
    }

    private func exercises(_ pack: Pack) -> some View {
        let items = pack.items ?? []
        return DepthSection(title: "Exercises") {
            if items.isEmpty {
                Text("No exercises yet. Edit the workout to add some.")
                    .font(PhoneFont.sub).foregroundStyle(Theme.text2)
                    .padding(16)
            }
            ForEach(items) { item in
                MotionRow(exerciseId: item.exerciseId, name: item.name, line: item.planLine(),
                          isTick: item.kind == .checklist || item.kind == .percentOfMax) { motion = $0 }
                if item.id != items.last?.id { DepthDivider(inset: 80) }
            }
        }
    }

    private func moves(_ pack: Pack) -> some View {
        let workout = pack.intervals
        let moves = workout?.moves ?? []
        return DepthSection(title: "Moves · \(pack.summary)") {
            if moves.isEmpty {
                Text("No moves yet. Edit the workout to add some.")
                    .font(PhoneFont.sub).foregroundStyle(Theme.text2)
                    .padding(16)
            }
            ForEach(moves) { move in
                MotionRow(exerciseId: move.exerciseId, name: move.name, line: move.amount) { motion = $0 }
                if move.id != moves.last?.id { DepthDivider(inset: 80) }
            }
            if let workout, !moves.isEmpty {
                DepthDivider(inset: 16)
                Text("\(workout.rounds) rounds · \(workout.restSec)s between moves · \(workout.roundRestSec)s between rounds")
                    .font(PhoneFont.foot).foregroundStyle(Theme.text2)
                    .padding(16)
            }
        }
    }

    /// A run's parts, in order; any other cardio is what it records.
    @ViewBuilder
    private func parts(_ pack: Pack) -> some View {
        if let runs = pack.runReps {
            let parts = runs.parts(indoors: pack.activity == .indoorRun)
            DepthSection(title: "Parts") {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    HStack {
                        Text(Self.name(of: part, reps: runs.reps)).font(PhoneFont.body).foregroundStyle(.white)
                        Spacer()
                        Text(Self.amount(of: part)).font(PhoneFont.sub).foregroundStyle(Theme.text2).monospacedDigit()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    if index < parts.count - 1 { DepthDivider(inset: 16) }
                }
            }
            if let target = runs.target ?? runs.kmh.map({ kmh in
                "\(Format.weight(kmh))\(runs.maxKmh.map { "–\(Format.weight($0))" } ?? "") km/h"
            }) {
                Text("Hold \(target)").font(PhoneFont.foot).foregroundStyle(Theme.text3).padding(.leading, 6)
            }
        } else {
            DepthSection(title: pack.activity?.name ?? "Cardio") {
                HStack(spacing: 12) {
                    Image(systemName: pack.symbol)
                        .font(.system(size: 28, weight: .regular))
                        .foregroundStyle(Theme.ice)
                        .frame(width: 56)
                    Text(pack.activity?.records ?? "Cardio")
                        .font(PhoneFont.body).foregroundStyle(.white)
                    Spacer()
                }
                .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 16))
            }
        }
    }

    private func remove(_ entry: WorkoutShelf.Entry) -> some View {
        SpotFormGroup(footnotes: [today.removeNote(entry)]) {
            SpotActionRow(title: entry.isBuiltIn ? "Remove from workouts" : "Delete workout", color: Theme.pulse) {
                confirmingRemove = true
            }
        }
    }

    // MARK: Words

    private func removeTitle(_ entry: WorkoutShelf.Entry) -> String {
        "\(entry.isBuiltIn ? "Remove" : "Delete") \(entry.pack.name)?"
    }

    /// The plan day a plan list belongs to; nil for any other workout.
    private func planDay(of entry: WorkoutShelf.Entry) -> String? {
        entry.libraryId.hasPrefix("day.") ? String(entry.libraryId.dropFirst("day.".count)) : nil
    }

    /// "On Monday, Thursday", "Not on a day".
    private func daysLine(_ entry: WorkoutShelf.Entry) -> String {
        var keys: [String]
        if let key = planDay(of: entry) {
            keys = [key]
        } else if entry.libraryId.hasPrefix("run."), entry.replaces == nil {
            keys = [String(entry.libraryId.dropFirst("run.".count))]
        } else {
            keys = today.planEdits.days(holding: entry.pack.id, planned: today.planPacks)
            if keys.isEmpty, entry.libraryId.hasPrefix("run.") { keys = [String(entry.libraryId.dropFirst("run.".count))] }
        }
        let titles = today.plan.days.filter { keys.contains($0.key) }.map(\.title)
        return titles.isEmpty ? "Not on a day. Start it from All workouts on the watch." : "On " + titles.joined(separator: ", ")
    }

    /// A run of one stretch has no number: "Run", not "Run 1".
    private static func name(of part: RunPart, reps: Int) -> String {
        switch part.kind {
        case .warmUp: "Warm up"
        case .run: reps > 1 ? "Run \(part.rep)" : "Run"
        case .walk: "Walk"
        case .coolDown: "Cool down"
        }
    }

    private static func amount(of part: RunPart) -> String {
        if let seconds = part.seconds { return seconds >= 120 && seconds % 60 == 0 ? "\(seconds / 60) min" : "\(seconds) s" }
        if let meters = part.meters { return meters >= 1000 && meters % 1000 == 0 ? "\(meters / 1000) km" : "\(meters) m" }
        return ""
    }
}

extension TodayModel {
    /// What removing a workout does, as the dialog and the page's footnote say it.
    func removeNote(_ entry: WorkoutShelf.Entry) -> String {
        guard entry.isBuiltIn else { return "It comes off every day. Sessions you've done stay in History." }
        let planned = entry.libraryId.hasPrefix("day.") || entry.libraryId.hasPrefix("run.")
            || planPacks.pack(entry.libraryId) != nil
        return planned
            ? "It leaves All workouts and Packs. The plan keeps it on its day, and you can put it back from the bottom of Packs."
            : "It leaves All workouts and Packs. You can put it back from the bottom of Packs."
    }
}
