import SwiftUI
import RepCoachCore

/// The library: every small pack there is, the user's and the plan's, each with the days it is on. A tap edits it
/// and puts it on any days; + makes a new one. No day has to be opened first.
struct PacksScreen: View {
    @Environment(TodayModel.self) private var today
    @State private var editing: Pack?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !own.isEmpty {
                        section("Yours", own)
                    }
                    ForEach(today.plan.days) { day in
                        let packs = today.planPacks.shelf(on: day.key).map(today.dressed)
                        if !packs.isEmpty {
                            section("\(day.title) · \(day.headline)", packs)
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
            .sheet(item: $editing) { pack in
                PackEditor(pack: pack, dayKey: nil) { editing = nil }
            }
            .sheet(isPresented: $adding) {
                AddPackSheet(dayKey: nil)
            }
            #if DEBUG
            .task {
                switch LaunchOptions.screen {
                case "packs-edit": editing = today.planPacks.shelf(on: today.dayKey).first.map(today.dressed)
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

    private func section(_ title: String, _ packs: [Pack]) -> some View {
        DepthSection(title: title) {
            ForEach(packs) { pack in
                Button { editing = pack } label: {
                    PhonePackRow(pack: pack, detail: "\(pack.summary) · \(days(of: pack))")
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
