import SwiftUI
import RepCoachCore

/// The library: every pack there is, the user's and the plan's (its runs and circuits, by day), each with the days
/// it is on. A tap edits it and puts it on any days; + makes a new one. No day has to be opened first.
struct PacksScreen: View {
    @Environment(TodayModel.self) private var today
    @State private var editing: Editing?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !own.isEmpty {
                        section("Yours", own, dayKey: nil)
                    }
                    ForEach(today.plan.days) { day in
                        let packs = planned(on: day.key)
                        if !packs.isEmpty {
                            section("\(day.title) · \(day.headline)", packs, dayKey: day.key)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(Theme.canvas.ignoresSafeArea())
            .voltWash()
            .navigationTitle("Packs")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("New pack")
                }
            }
            .sheet(item: $editing) { editing in
                PackEditor(pack: editing.pack, dayKey: editing.dayKey) { self.editing = nil }
            }
            .sheet(isPresented: $adding) {
                AddPackSheet(dayKey: nil)
            }
            #if DEBUG
            .task {
                switch LaunchOptions.screen {
                case "packs-edit":
                    editing = today.planPacks.shelf(on: today.dayKey).first.map { Editing(pack: today.dressed($0)) }
                case "packs-new": adding = true
                default: break
                }
            }
            #endif
        }
    }

    private var own: [Pack] {
        today.planEdits.packs.values.sorted { $0.name < $1.name }.map(today.dressed)
    }

    /// A pack being edited, with the day whose run it is (every day's run has the same id).
    private struct Editing: Identifiable {
        var pack: Pack
        var dayKey: String?
        var id: String { pack.id }
    }

    /// The plan's run of a day, while it is still on it, and the plan's circuits.
    private func planned(on dayKey: String) -> [Pack] {
        let onDay = today.planEdits.packIds(on: dayKey, planned: today.planPacks)
        let run = onDay.contains(Pack.runId) ? today.planPacks.runs[dayKey] : nil
        return ((run.map { [$0] } ?? []) + today.planPacks.shelf(on: dayKey)).map(today.dressed)
    }

    private func section(_ title: String, _ packs: [Pack], dayKey: String?) -> some View {
        DepthSection(title: title) {
            ForEach(packs) { pack in
                Button { editing = Editing(pack: pack, dayKey: pack.id == Pack.runId ? dayKey : nil) } label: {
                    // A day's run is its own, so it needs no list of days.
                    PhonePackRow(pack: pack,
                                 detail: pack.id == Pack.runId ? pack.summary : "\(pack.summary) · \(days(of: pack))")
                }
                .buttonStyle(RowPressStyle())
                if pack.id != packs.last?.id { DepthDivider() }
            }
        }
    }

    /// "Mon, Sat", or that it is not on one.
    private func days(of pack: Pack) -> String {
        let keys = Set(today.planEdits.days(holding: pack.id, planned: today.planPacks))
        let titles = today.plan.days.filter { keys.contains($0.key) }.map { String($0.title.prefix(3)) }
        return titles.isEmpty ? "Not on a day" : titles.joined(separator: ", ")
    }
}
