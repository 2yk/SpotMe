import SwiftUI
import RepCoachCore

/// Add workout: a new run or other cardio, HIIT, core or strength pack, or a ready-made one to start from.
/// From a day on Plan, also one of yours or one of the plan's packs that isn't on the day.
struct AddPackSheet: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    @Environment(\.dismiss) private var dismiss
    /// The day it adds to; nil from the library.
    let dayKey: String?
    /// The new pack being filled in, in this same sheet.
    @State var draft: Pack?

    var body: some View {
        if let draft {
            PackEditor(pack: draft, dayKey: dayKey) { dismiss() }
        } else {
            list
        }
    }

    private var list: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    DepthSection(title: "New") {
                        ForEach(Self.blanks, id: \.label) { blank in
                            row(blank.pack, name: blank.label, detail: blank.detail) { draft = blank.pack }
                            if blank.label != Self.blanks.last?.label { DepthDivider() }
                        }
                    }
                    if !others.isEmpty {
                        DepthSection(title: "Yours") {
                            ForEach(others) { pack in
                                row(pack) { add(pack) }
                                if pack.id != others.last?.id { DepthDivider() }
                            }
                        }
                    }
                    if !planned.isEmpty {
                        DepthSection(title: "From the plan") {
                            ForEach(planned, id: \.pack.id) { entry in
                                row(entry.pack, detail: "\(entry.day) · \(entry.pack.summary)") { add(entry.pack) }
                                if entry.pack.id != planned.last?.pack.id { DepthDivider() }
                            }
                        }
                    }
                    readyMade("Ready-made workouts", today.readyWorkouts)
                    readyMade("Ready-made circuits", Pack.starters)
                }
                .padding(.horizontal, 16)
                .padding(.top, 76)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            SpotSheetBar(title: dayKey == nil ? "New pack" : "Add workout", onLeading: { dismiss() })
        }
        .background(Theme.sheet)
        .sheetSurface()
    }

    /// Each opens in the editor as a new pack, to change or put on a day.
    private func readyMade(_ title: String, _ packs: [Pack]) -> some View {
        DepthSection(title: title) {
            ForEach(packs) { pack in
                row(pack) {
                    var copy = pack
                    copy.id = ""
                    draft = copy
                }
                if pack.id != packs.last?.id { DepthDivider() }
            }
        }
    }

    private func row(_ pack: Pack, name: String? = nil, detail: String? = nil,
                     action: @escaping () -> Void) -> some View {
        var shown = pack
        if let name { shown.name = name }
        return Button(action: action) { PhonePackRow(pack: shown, detail: detail) }
            .buttonStyle(RowPressStyle())
    }

    private var onDay: Set<String> {
        Set(dayKey.map { today.planEdits.packIds(on: $0, planned: today.planPacks) } ?? [])
    }

    /// The user's packs that aren't on this day yet. The library lists them itself.
    private var others: [Pack] {
        guard dayKey != nil else { return [] }
        return today.planEdits.packs.values.filter { !onDay.contains($0.id) }.sorted { $0.name < $1.name }
    }

    /// The plan's packs that aren't on this day, with the day each comes from.
    private var planned: [(day: String, pack: Pack)] {
        guard dayKey != nil else { return [] }
        let onDay = onDay
        return today.plan.days.flatMap { day in
            today.planPacks.shelf(on: day.key).filter { !onDay.contains($0.id) }.map { (day.title, today.dressed($0)) }
        }
    }

    private func add(_ pack: Pack) {
        guard let dayKey else { return }
        today.editPlan { $0.addPack(pack.id, to: dayKey, planned: today.planPacks) }
        sync.sendContext()
        dismiss()
    }

    private static let blanks: [(label: String, detail: String, pack: Pack)] = [
        ("Run or cardio", "Outdoor or indoor run, cycle, elliptical, Stair Master",
         Pack(id: "", name: CardioActivity.outdoorRun.name, kind: .cardio, activity: .outdoorRun, goalMinutes: 30)),
        ("HIIT", "Timed moves in rounds",
         Pack(id: "", name: "HIIT", kind: .intervals, intervals: IntervalWorkout(style: .hiit, restSec: 30, rounds: 4))),
        ("Core", "A short circuit of core moves",
         Pack(id: "", name: "Core", kind: .intervals, intervals: IntervalWorkout(style: .core))),
        ("Strength pack", "Exercises logged set by set. On a day they join its workout",
         Pack(id: "", name: "Calisthenics", kind: .strength, items: [])),
    ]
}
