import SwiftUI
import RepCoachCore

extension Pack {
    var symbol: String {
        switch kind {
        case .cardio: activity?.symbol ?? "figure.run"
        case .intervals: intervals?.style == .core ? "figure.core.training" : "figure.highintensity.intervaltraining"
        case .strength: "figure.strengthtraining.functional"
        }
    }

    var tint: Color {
        switch kind {
        case .cardio: Theme.ice
        case .intervals: Theme.ember
        case .strength: Theme.volt
        }
    }
}

/// A pack on Today, or in the Other workout list: its icon, name and size, with a check once it was done today.
struct PackRow: View {
    let pack: Pack
    var done = false

    var body: some View {
        HStack(spacing: pt(7)) {
            Image(systemName: pack.symbol)
                .font(.system(size: pt(14), weight: .semibold))
                .foregroundStyle(pack.tint)
                .frame(width: pt(28), height: pt(28))
                .background(Circle().fill(pack.tint.opacity(0.17)))
            VStack(alignment: .leading, spacing: 0) {
                Text(pack.name)
                    .role(.row, done ? Theme.text2 : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(pack.summary).role(.detail, Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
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
        .accessibilityLabel("\(pack.name), \(pack.summary)\(done ? ", done" : "")")
    }
}

/// Other workout: any cardio, or any pack, started without being on the day.
struct OtherWorkoutSheet: View {
    @Environment(TodayModel.self) private var today
    let onPick: (Pack) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: pt(4)) {
                ForEach(CardioActivity.allCases) { activity in
                    row(Pack(id: "quick-\(activity.rawValue)", name: activity.name, kind: .cardio, activity: activity))
                }
                ForEach(own) { row($0) }
                ForEach(Pack.starters) { row($0) }
            }
            .padding(.horizontal, Metrics.side)
            .padding(.top, Metrics.sheetTop)
            .padding(.bottom, Metrics.bottom)
        }
        .ignoresSafeArea()
        .topFade()
        .barTitle("Start", close: true)
    }

    private var own: [Pack] {
        today.planEdits.packs.values.sorted { $0.name < $1.name }
    }

    private func row(_ pack: Pack) -> some View {
        Button { onPick(pack) } label: { PackRow(pack: pack) }
            .buttonStyle(RowButtonStyle())
    }
}
