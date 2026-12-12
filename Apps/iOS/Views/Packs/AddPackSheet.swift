import SwiftUI
import RepCoachCore

/// Add workout, from Plan: a new run or other cardio, HIIT, core or strength workout; one of yours from another
/// day; or a ready-made circuit to start from.
struct AddPackSheet: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    @Environment(\.dismiss) private var dismiss
    let dayKey: String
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
                    DepthSection(title: "Ready-made") {
                        ForEach(Pack.starters) { starter in
                            row(starter) {
                                var copy = starter
                                copy.id = ""
                                draft = copy
                            }
                            if starter.id != Pack.starters.last?.id { DepthDivider() }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 76)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            SpotSheetBar(title: "Add workout", onLeading: { dismiss() })
        }
        .background(Theme.sheet)
        .sheetSurface()
    }

    private func row(_ pack: Pack, name: String? = nil, detail: String? = nil,
                     action: @escaping () -> Void) -> some View {
        var shown = pack
        if let name { shown.name = name }
        return Button(action: action) { PhonePackRow(pack: shown, detail: detail) }
            .buttonStyle(RowPressStyle())
    }

    /// The user's packs that aren't on this day yet.
    private var others: [Pack] {
        let onDay = Set(today.planEdits.packIds(on: dayKey, planned: today.planPacks))
        return today.planEdits.packs.values.filter { !onDay.contains($0.id) }.sorted { $0.name < $1.name }
    }

    private func add(_ pack: Pack) {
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
        ("Strength list", "Calisthenics or any exercises, logged set by set",
         Pack(id: "", name: "Calisthenics", kind: .strength, items: [])),
    ]
}
