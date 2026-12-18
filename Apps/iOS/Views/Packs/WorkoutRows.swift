import SwiftUI
import RepCoachCore

/// A workout in the Packs list: its category's icon, name and size, and a strip of its exercises' figures, so the
/// list shows what each one is made of.
struct WorkoutRow: View {
    let entry: WorkoutShelf.Entry
    let category: WorkoutShelf.Category

    var body: some View {
        let pack = entry.pack
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                PackIcon(pack: pack, category: category)
                VStack(alignment: .leading, spacing: 0) {
                    Text(pack.name)
                        .font(PhoneFont.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(detail)
                        .font(PhoneFont.sub)
                        .foregroundStyle(Theme.text2)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.text3)
            }
            MotionStrip(exerciseIds: pack.motionIds)
                .padding(.leading, 56)
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 16))
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "9 exercises · Weights B", "30 min · yours".
    private var detail: String {
        var parts = [entry.pack.summary]
        if entry.libraryId.hasPrefix("day."), let plans = entry.pack.note { parts.append(plans) }
        if entry.replaces != nil { parts.append("edited") } else if !entry.isBuiltIn { parts.append("yours") }
        return parts.joined(separator: " · ")
    }
}

/// Up to six of an exercise list's figures, still, in a row, and how many more there are.
struct MotionStrip: View {
    let exerciseIds: [String]
    var size: CGFloat = 38
    private static let shown = 6

    var body: some View {
        let figures = distinct
        if !figures.isEmpty {
            HStack(spacing: 6) {
                ForEach(figures.prefix(Self.shown), id: \.figure.id) { figure in
                    FigureView(exercise: figure, yaw: figure.figure.openingYaw, size: size, moving: false)
                        .frame(width: size, height: size)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
                }
                if figures.count > Self.shown {
                    Text("+\(figures.count - Self.shown)")
                        .font(PhoneFont.foot)
                        .foregroundStyle(Theme.text2)
                        .frame(minWidth: 28)
                }
                Spacer(minLength: 0)
            }
            .accessibilityHidden(true)
        }
    }

    /// One figure for each exercise that has one; two exercises that share a figure show it once.
    private var distinct: [ExerciseFigure] {
        var seen = Set<String>()
        return exerciseIds.compactMap { ExerciseFigure.of(exerciseId: $0) }.filter { seen.insert($0.figure.id).inserted }
    }
}

/// An exercise of a workout and what to do: its figure still on the left (the clock for a tick-off), the name and the
/// numbers. Tapping it, where it has a figure, shows the motion.
struct MotionRow: View {
    let exerciseId: String?
    let name: String
    let line: String
    var isTick = false
    let onOpen: (Motion) -> Void

    var body: some View {
        let figure = exerciseId.flatMap { ExerciseFigure.of(exerciseId: $0) }
        let row = HStack(spacing: 12) {
            Group {
                if let figure {
                    FigureView(exercise: figure, yaw: figure.figure.openingYaw, size: 56, moving: false)
                } else if isTick {
                    Image(systemName: "clock")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(Theme.text2)
                } else {
                    Color.clear
                }
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(PhoneFont.headline).foregroundStyle(.white).lineLimit(2)
                if !line.isEmpty { Text(line).font(PhoneFont.sub).foregroundStyle(Theme.text2).lineLimit(2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if figure != nil {
                Image(systemName: "play.circle")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(Theme.text3)
                    .accessibilityHidden(true)
            }
        }
        .padding(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16))
        .frame(minHeight: 72)
        .contentShape(Rectangle())
        if figure != nil, let exerciseId {
            Button { onOpen(Motion(exerciseId: exerciseId, name: name, line: line)) } label: { row }
                .buttonStyle(RowPressStyle())
                .accessibilityHint("Shows how it moves")
        } else {
            row.accessibilityElement(children: .combine)
        }
    }
}

/// An exercise on show in the motion sheet.
struct Motion: Identifiable, Hashable {
    var exerciseId: String
    var name: String
    var line: String
    var id: String { exerciseId }
}

/// How an exercise moves: its figure at full size, repeating its rep, turned by a drag; the cue and the numbers.
struct MotionSheet: View {
    let motion: Motion
    @State private var turn = 0.0
    @State private var turnAtStart = 0.0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(spacing: 14) {
                    if let figure = ExerciseFigure.of(exerciseId: motion.exerciseId) {
                        FigureView(exercise: figure, yaw: figure.figure.openingYaw + turn, size: 280)
                            .gesture(DragGesture()
                                .onChanged { turn = turnAtStart + $0.translation.width * 0.6 }
                                .onEnded { _ in turnAtStart = turn })
                            .accessibilityHidden(true)
                        Text("Drag to turn it").font(PhoneFont.foot).foregroundStyle(Theme.text3)
                    }
                    Text(motion.name)
                        .font(PhoneFont.title2)
                        .multilineTextAlignment(.center)
                    if !motion.line.isEmpty {
                        Text(motion.line).font(PhoneFont.body).foregroundStyle(Theme.text2)
                    }
                    if let cue {
                        Text(cue)
                            .font(PhoneFont.body)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    if let area {
                        Text(area).depthEyebrow().padding(.top, 4)
                    }
                }
                .padding(.top, 56)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
            }
            SheetCloseButton()
                .padding(.trailing, 12)
                .padding(.top, 20)
        }
        .background(Theme.sheet)
        .presentationDetents([.large])
    }

    private var cue: String? {
        ExerciseFigure.of(exerciseId: motion.exerciseId)?.cue
    }

    private var area: String? {
        ExerciseDatabase.shared?.entry(forExerciseId: motion.exerciseId)?.bodyPart.capitalized
    }
}
