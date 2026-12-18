import SwiftUI
import RepCoachCore

/// Every workout there is, by kind of training: the same categories, in the same order, as All workouts on the
/// watch. Each shows the figures of its exercises; a tap opens the workout with every motion. Add a workout in a
/// category with its +, change or remove any of them, and put back what was removed.
struct PacksScreen: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    /// Opens the Plan tab; `today.planFocus` says on which day.
    var showPlan: () -> Void = {}
    @State private var path: [String] = []
    @State private var editing: Editing?
    @State private var adding: Adding?
    @State private var removing: WorkoutShelf.Entry?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(today.shelves) { shelf in
                        section(shelf)
                    }
                    removed
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(Theme.canvas.ignoresSafeArea())
            .voltWash()
            .navigationTitle("Packs")
            .navigationDestination(for: String.self) { libraryId in
                WorkoutDetailScreen(libraryId: libraryId, onEdit: { editing = draft(for: $0) }, onShowPlan: showPlan)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = Adding(category: nil) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("New workout")
                }
            }
            .sheet(item: $editing) { editing in
                PackEditor(pack: editing.pack, dayKey: editing.dayKey) { self.editing = nil }
            }
            .sheet(item: $adding) { adding in
                AddPackSheet(dayKey: nil, category: adding.category)
            }
            .confirmationDialog(removing.map { "\($0.isBuiltIn ? "Remove" : "Delete") \($0.pack.name)?" } ?? "",
                                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                                titleVisibility: .visible, presenting: removing) { entry in
                Button(entry.isBuiltIn ? "Remove" : "Delete", role: .destructive) {
                    today.editPlan { $0.removeWorkout(entry) }
                    sync.sendContext()
                }
            } message: { entry in
                Text(today.removeNote(entry))
            }
            #if DEBUG
            .task {
                switch LaunchOptions.screen {
                case "packs-edit":
                    editing = today.planPacks.shelf(on: today.dayKey).first.map { Editing(pack: today.dressed($0)) }
                case "packs-new": adding = Adding(category: nil)
                case "packs-add": adding = Adding(category: .splits)
                case "packs-detail":
                    path = [UserDefaults.standard.string(forKey: "workout") ?? "ready-push"]
                default: break
                }
            }
            #endif
        }
    }

    // MARK: Categories

    private func section(_ shelf: WorkoutShelf) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: shelf.category.symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(shelf.category.tint)
                    .frame(width: 18)
                Text(shelf.category.title).depthEyebrow()
                Text("\(shelf.entries.count)").depthEyebrow(Theme.text3)
                Spacer()
                Button { adding = Adding(category: shelf.category) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.text2)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("New \(shelf.category.title) workout")
            }
            .padding(.leading, 6)
            VStack(spacing: 0) {
                ForEach(shelf.entries) { entry in
                    NavigationLink(value: entry.libraryId) { WorkoutRow(entry: entry, category: shelf.category) }
                        .buttonStyle(RowPressStyle())
                        .contextMenu { menu(entry) }
                    if entry.id != shelf.entries.last?.id { DepthDivider() }
                }
            }
            .depthRows()
        }
    }

    @ViewBuilder
    private func menu(_ entry: WorkoutShelf.Entry) -> some View {
        if entry.libraryId.hasPrefix("day.") {
            Button("Edit in Plan", systemImage: "pencil") {
                today.planFocus = String(entry.libraryId.dropFirst("day.".count))
                showPlan()
            }
        } else {
            Button("Edit", systemImage: "pencil") { editing = draft(for: entry) }
        }
        if entry.replaces != nil {
            Button("Reset to the original", systemImage: "arrow.uturn.backward") {
                today.editPlan { $0.revertWorkout(entry, planned: today.planPacks) }
                sync.sendContext()
            }
        }
        Button(entry.isBuiltIn ? "Remove" : "Delete", systemImage: "minus.circle", role: .destructive) {
            removing = entry
        }
    }

    /// What was taken out, each with a Put back.
    @ViewBuilder
    private var removed: some View {
        let entries = today.removedWorkouts
        if !entries.isEmpty {
            DepthSection(title: "Removed") {
                ForEach(entries) { entry in
                    HStack(spacing: 12) {
                        PackIcon(pack: entry.pack, category: entry.category)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(entry.pack.name).font(PhoneFont.headline).foregroundStyle(Theme.text2).lineLimit(2)
                            Text(entry.category.title).font(PhoneFont.sub).foregroundStyle(Theme.text3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Put back") {
                            today.editPlan { $0.restoreWorkout(entry.libraryId) }
                            sync.sendContext()
                        }
                        .font(PhoneFont.sub)
                        .foregroundStyle(Theme.volt)
                        .frame(minHeight: 44)
                    }
                    .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 16))
                    if entry.id != entries.last?.id { DepthDivider() }
                }
            }
        }
    }

    // MARK: Editing

    /// A pack being edited, with the day whose run it is (every day's run has the same id).
    private struct Editing: Identifiable {
        var pack: Pack
        var dayKey: String?
        var id: String { pack.id.isEmpty ? "new-\(pack.name)" : pack.id }
    }

    private struct Adding: Identifiable {
        var category: WorkoutShelf.Category?
        var id: String { category?.rawValue ?? "all" }
    }

    /// The workout as the editor takes it. A plan's, a ready-made one or a quick start opens as a copy that stays
    /// in its place once saved, even renamed; the user's own, and a version of a built-in one, open as they are.
    private func draft(for entry: WorkoutShelf.Entry) -> Editing {
        var pack = entry.pack
        let runDay = entry.libraryId.hasPrefix("run.") ? String(entry.libraryId.dropFirst("run.".count)) : nil
        guard entry.isBuiltIn, entry.replaces == nil else {
            // A version made before `basedOn` was found by its name; it keeps its place once renamed too.
            if entry.replaces != nil, pack.basedOn == nil { pack.basedOn = entry.libraryId }
            return Editing(pack: pack, dayKey: nil)
        }
        pack.basedOn = entry.libraryId
        pack.category = entry.category
        if let runDay {
            // Each day's run has the same id; the day says which one.
            pack.id = Pack.runId
            return Editing(pack: pack, dayKey: runDay)
        }
        // The plan's circuits keep their ids, so that the days they are on follow the copy.
        if today.planPacks.pack(pack.id) == nil { pack.id = "" }
        return Editing(pack: pack, dayKey: nil)
    }
}
