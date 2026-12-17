import SwiftUI
import RepCoachCore

/// A pack on Today, or in the All workouts list: its icon, name and size, with a check once it was done today.
struct PackRow: View {
    let pack: Pack
    var done = false
    /// In place of the pack's own icon.
    var symbol: String?
    /// In place of the pack's size.
    var detail: String?

    var body: some View {
        HStack(spacing: pt(7)) {
            Image(systemName: symbol ?? pack.symbol)
                .font(.system(size: pt(14), weight: .semibold))
                .foregroundStyle(pack.tint)
                .frame(width: pt(28), height: pt(28))
                .background(Circle().fill(pack.tint.opacity(0.17)))
            VStack(alignment: .leading, spacing: 0) {
                Text(pack.name)
                    .role(.row, done ? Theme.text2 : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(detail ?? pack.summary).role(.detail, Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: pt(13), weight: .heavy))
                    .foregroundStyle(Theme.mint)
            }
        }
        .padding(EdgeInsets(top: pt(6), leading: pt(8), bottom: pt(6), trailing: pt(10)))
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(pack.name), \(detail ?? pack.summary)\(done ? ", done" : "")")
    }
}

/// All workouts: by kind, then the one to start. Any of them, whatever the day.
struct AllWorkoutsSheet: View {
    @Environment(TodayModel.self) private var today
    let onPick: (Pack) -> Void
    @State private var path: [WorkoutShelf.Category] = []

    var body: some View {
        let shelves = today.shelves
        ScrollView {
            VStack(spacing: pt(4)) {
                ForEach(shelves) { shelf in
                    Button { path.append(shelf.category) } label: { ShelfRow(shelf: shelf) }
                        .buttonStyle(RowButtonStyle())
                }
            }
            .padding(.horizontal, Metrics.side)
            .padding(.top, Metrics.sheetTop)
            .padding(.bottom, Metrics.bottom)
        }
        .ignoresSafeArea()
        .topFade()
        .navigationDestination(isPresented: shown) {
            if let category = path.last, let shelf = shelves.first(where: { $0.category == category }) {
                ShelfList(shelf: shelf, done: today.donePacks, onPick: onPick)
            }
        }
        .barTitle("Workouts", close: true)
        #if DEBUG
        // Screenshots: `-shelf runs` opens on that kind.
        .onAppear {
            if let shelf = UserDefaults.standard.string(forKey: "shelf").flatMap(WorkoutShelf.Category.init) {
                path = [shelf]
            }
        }
        #endif
    }

    private var shown: Binding<Bool> {
        Binding(get: { !path.isEmpty }, set: { if !$0 { path = [] } })
    }
}

/// A kind of workout: its icon, name and how many there are.
private struct ShelfRow: View {
    let shelf: WorkoutShelf

    var body: some View {
        HStack(spacing: pt(7)) {
            Image(systemName: shelf.category.symbol)
                .font(.system(size: pt(14), weight: .semibold))
                .foregroundStyle(shelf.category.tint)
                .frame(width: pt(28), height: pt(28))
                .background(Circle().fill(shelf.category.tint.opacity(0.17)))
            Text(shelf.category.title).role(.row).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Text("\(shelf.packs.count)").role(.detail, Theme.text3)
            Image(systemName: "chevron.right")
                .font(.system(size: pt(10), weight: .bold))
                .foregroundStyle(Theme.text3)
        }
        .padding(EdgeInsets(top: pt(6), leading: pt(8), bottom: pt(6), trailing: pt(10)))
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(shelf.category.title), \(shelf.packs.count)")
    }
}

private struct ShelfList: View {
    let shelf: WorkoutShelf
    let done: Set<String>
    let onPick: (Pack) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: pt(4)) {
                ForEach(shelf.packs) { pack in
                    Button { onPick(pack) } label: {
                        // A list of exercises wears its kind's icon: a day's own and another's look alike here.
                        // A renamed list of the plan's says which it was: "Weights A · 9 exercises".
                        PackRow(pack: pack, done: done.contains(pack.id),
                                symbol: pack.kind == .strength ? shelf.category.symbol : nil,
                                detail: pack.kind == .strength ? pack.note.map { "\($0) · \(pack.summary)" } : nil)
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
            .padding(.horizontal, Metrics.side)
            .padding(.bottom, Metrics.bottom)
        }
        .navigationTitle(shelf.category.title)
        .containerBackground(.black, for: .navigation)
    }
}

private extension WorkoutShelf.Category {
    var symbol: String {
        switch self {
        case .weights: "dumbbell.fill"
        case .splits: "figure.strengthtraining.traditional"
        case .muscles: "figure.arms.open"
        case .fullBody: "figure.cross.training"
        case .calisthenics: "figure.strengthtraining.functional"
        case .runs: "figure.run"
        case .circuits: "bolt.fill"
        case .cardio: "figure.elliptical"
        case .recovery: "figure.cooldown"
        }
    }

    var tint: Color {
        switch self {
        case .weights, .splits, .muscles, .fullBody, .calisthenics: Theme.volt
        case .runs, .cardio: Theme.ice
        case .circuits: Theme.ember
        case .recovery: Theme.mint
        }
    }
}
