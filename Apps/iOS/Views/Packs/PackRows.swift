import SwiftUI
import RepCoachCore

/// A pack in a list: its icon, name and size.
struct PhonePackRow: View {
    let pack: Pack
    var detail: String?
    var done = false
    /// The pack whose exercises the screen shows below.
    var shown = false

    var body: some View {
        HStack(spacing: 12) {
            PackIcon(pack: pack)
            VStack(alignment: .leading, spacing: 0) {
                Text(pack.name)
                    .font(PhoneFont.headline)
                    .foregroundStyle(shown ? Theme.volt : done ? Theme.text2 : .white)
                    .lineLimit(2)
                Text(detail ?? pack.summary)
                    .font(PhoneFont.sub)
                    .foregroundStyle(Theme.text2)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.mint)
                    .frame(width: 20)
            }
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 16))
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(shown ? .isSelected : [])
    }
}

struct PackIcon: View {
    let pack: Pack

    var body: some View {
        Image(systemName: pack.symbol)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(pack.tint)
            .frame(width: 44, height: 44)
            .background(Circle().fill(pack.tint.opacity(0.16)))
            .accessibilityHidden(true)
    }
}

/// Today, on a day with more than the gym workout: all of the day's workouts in order, each with a check once done.
/// A split day's small packs are picked here: a tap shows that pack's exercises below.
struct TodayPacksSection: View {
    @Environment(TodayModel.self) private var today
    let onOpen: (Pack) -> Void

    var body: some View {
        DepthSection(title: today.showsAsToday ? "Today's workouts" : "Workouts") {
            ForEach(today.packs) { pack in
                let done = today.donePacks.contains(pack.id)
                if pack.isMain {
                    // The gym workout is the rest of this screen.
                    PhonePackRow(pack: pack, detail: "\(today.day.items.count) exercises", done: done)
                } else if today.isSplit, pack.kind == .strength {
                    Button { withAnimation(.snappy) { today.selectPack(pack.id) } } label: {
                        PhonePackRow(pack: pack, done: done, shown: today.packId == pack.id)
                    }
                    .buttonStyle(RowPressStyle())
                } else {
                    Button { onOpen(pack) } label: { PhonePackRow(pack: pack, done: done) }
                        .buttonStyle(RowPressStyle())
                }
                if pack.id != today.packs.last?.id { DepthDivider() }
            }
        }
    }
}

/// The day's workouts on Plan: in order, each with a menu to move it or take it off the day, and Add workout. Where
/// the day has one gym workout, it stays and its exercises are listed below.
struct PlanPacksSection: View {
    @Environment(TodayModel.self) private var today
    @Environment(PhoneSync.self) private var sync
    /// The day as the user has it.
    let day: PlanDay
    let onEdit: (Pack) -> Void
    let onAdd: () -> Void

    var body: some View {
        let packs = today.packs(on: day)
        DepthSection(title: "Workouts") {
            ForEach(Array(packs.enumerated()), id: \.element.id) { index, pack in
                HStack(spacing: 0) {
                    if pack.isMain {
                        PhonePackRow(pack: pack, detail: "\(day.items.count) exercises, below")
                    } else {
                        Button { onEdit(pack) } label: { PhonePackRow(pack: pack) }
                            .buttonStyle(RowPressStyle())
                    }
                    if packs.count > 1 || !pack.isMain { menu(pack, at: index, in: packs) }
                }
                DepthDivider()
            }
            Button(action: onAdd) {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 44)
                    Text("Add workout").font(PhoneFont.headline)
                }
                .foregroundStyle(Theme.volt)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowPressStyle())
        }
    }

    private func menu(_ pack: Pack, at index: Int, in packs: [Pack]) -> some View {
        Menu {
            if index > 0 {
                Button("Move up", systemImage: "arrow.up") { swap(packs, index, index - 1) }
            }
            if index < packs.count - 1 {
                Button("Move down", systemImage: "arrow.down") { swap(packs, index, index + 1) }
            }
            if !pack.isMain {
                Button("Remove from \(day.title)", systemImage: "minus.circle", role: .destructive) {
                    change { $0.removePack(pack.id, from: day.key, planned: today.planPacks) }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.text2)
                .frame(width: 48, height: 64)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Options for \(pack.name)")
    }

    private func swap(_ packs: [Pack], _ from: Int, _ to: Int) {
        var ids = packs.map(\.id)
        ids.swapAt(from, to)
        change { $0.setPackIds(ids, on: day.key, planned: today.planPacks) }
    }

    private func change(_ edit: (inout PlanEdits) -> Void) {
        withAnimation(.snappy) { today.editPlan(edit) }
        sync.sendContext()
    }
}

/// A pack from Today: what it holds. It is started on the watch.
struct PackDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let pack: Pack

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        PackIcon(pack: pack)
                        Text(pack.summary).font(PhoneFont.sub).foregroundStyle(Theme.text2)
                    }
                    .padding(.horizontal, 6)
                    contents
                    Text("Start it on your watch.")
                        .font(PhoneFont.foot)
                        .foregroundStyle(Theme.text3)
                        .padding(.horizontal, 16)
                }
                .padding(.horizontal, 16)
                .padding(.top, 76)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            SpotSheetBar(title: pack.name, leading: "Close", onLeading: { dismiss() })
        }
        .background(Theme.sheet)
        .sheetSurface()
    }

    @ViewBuilder
    private var contents: some View {
        if let note = pack.note {
            Text(note)
                .font(PhoneFont.sub)
                .foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
        }
        if let intervals = pack.intervals {
            SpotFormGroup(title: "Moves", footnotes: [rests(intervals)]) {
                ForEach(intervals.moves) { move in
                    SpotRow(title: move.name) { SpotValue(text: move.amount, color: Theme.text2) }
                }
            }
        }
        if let items = pack.items {
            SpotFormGroup(title: "Exercises") {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.name).font(PhoneFont.headline)
                        Text(item.planLine()).font(PhoneFont.sub).foregroundStyle(Theme.text2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                }
            }
        }
    }

    private func rests(_ intervals: IntervalWorkout) -> String {
        var parts = ["\(intervals.restSec)s between moves"]
        if intervals.rounds > 1 { parts.append("\(intervals.roundRestSec)s between rounds") }
        return "Rest: " + parts.joined(separator: ", ") + "."
    }
}
