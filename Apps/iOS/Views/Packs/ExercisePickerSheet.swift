import SwiftUI
import RepCoachCore

/// Every exercise there is, to add to a circuit or a list: searched by name or narrowed by body part. As Swap does,
/// it leaves out what the injury settings rule out and marks what to take care with.
struct ExercisePickerSheet: View {
    enum Pick {
        case exercise(PlanItem)
        /// A move typed by hand.
        case named(String)
        /// A new exercise of the user's own, by name and how it is logged.
        case new(String, ItemKind)
    }

    @Environment(TodayModel.self) private var today
    @Environment(\.dismiss) private var dismiss
    let excluding: Set<String>
    var allowsOwn = false
    var allowsNew = false
    let onPick: (Pick) -> Void
    @State private var search = ""
    @State private var part = ""
    @State private var all: [Choice] = []

    private struct Choice: Identifiable {
        let item: PlanItem
        let part: String
        let takeCare: Bool

        var id: String { item.exerciseId }
    }

    var body: some View {
        let shown = all.filter {
            !excluding.contains($0.id) && (part.isEmpty || $0.part == part)
                && (search.isEmpty || $0.item.name.localizedCaseInsensitiveContains(search))
        }
        let typed = search.trimmingCharacters(in: .whitespacesAndNewlines)
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SpotFormGroup {
                        SpotTextRow(prompt: "Search", text: $search, capitalization: .never)
                        SpotMenuRow(title: "Body part", selection: $part,
                                    options: [(value: "", title: "All")]
                                        + Set(all.map(\.part)).sorted().map { (value: $0, title: $0) })
                        if allowsOwn, !typed.isEmpty {
                            SpotActionRow(title: "Add \"\(typed)\" as your own", icon: "plus") { pick(.named(typed)) }
                        }
                        if allowsNew, !typed.isEmpty {
                            SpotActionRow(title: "New: \(typed), weight and reps", icon: "plus") {
                                pick(.new(typed, .weighted))
                            }
                            SpotActionRow(title: "New: \(typed), reps", icon: "plus") { pick(.new(typed, .reps)) }
                            SpotActionRow(title: "New: \(typed), timed hold", icon: "plus") { pick(.new(typed, .timed)) }
                        }
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(shown) { choice in
                            Button { pick(.exercise(choice.item)) } label: { row(choice) }
                                .buttonStyle(RowPressStyle())
                            if choice.id != shown.last?.id { DepthDivider(inset: 16) }
                        }
                    }
                    .depthRows()
                }
                .padding(.horizontal, 16)
                .padding(.top, 76)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            SpotSheetBar(title: "Add exercise", onLeading: { dismiss() })
        }
        .background(Theme.sheet)
        .sheetSurface()
        .task { all = load() }
    }

    private func row(_ choice: Choice) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(choice.item.name).font(PhoneFont.headline).foregroundStyle(.white)
                Text(choice.part).font(PhoneFont.foot).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if choice.takeCare { Chip(text: "TAKE CARE", tint: Theme.ember) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func pick(_ pick: Pick) {
        onPick(pick)
        dismiss()
    }

    /// The database, standing in with the plan's own exercise where it is one (so it keeps that history), then the
    /// user's own exercises.
    private func load() -> [Choice] {
        let library = today.library.filter { $0.kind != .checklist && $0.kind != .percentOfMax }
        let byId = Dictionary(library.map { ($0.exerciseId, $0) }, uniquingKeysWith: { first, _ in first })
        var used = Set<String>()
        var choices: [Choice] = []
        for exercise in ExerciseDatabase.shared?.exercises ?? [] {
            let strain = today.settings.injuryAreas.map { exercise.injury[$0] ?? 0 }.max() ?? 0
            let planned = ([exercise.id] + exercise.planIds).compactMap { byId[$0] }.first
            used.formUnion([exercise.id] + exercise.planIds)
            guard strain < 3 else { continue }
            let item = planned ?? PlanItem(database: exercise)
            choices.append(Choice(item: item, part: exercise.bodyPart.capitalized, takeCare: strain == 2))
        }
        choices += library.filter { !used.contains($0.exerciseId) }
            .map { Choice(item: $0, part: $0.group, takeCare: false) }
        var seen = Set<String>()
        return choices.filter { seen.insert($0.id).inserted }
            .sorted { $0.item.name.localizedCaseInsensitiveCompare($1.item.name) == .orderedAscending }
    }
}
