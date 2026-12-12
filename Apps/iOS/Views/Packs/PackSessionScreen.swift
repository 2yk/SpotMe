import SwiftUI
import RepCoachCore

/// One run, cardio or interval session: its time, what it measured, heart rate and effort.
struct PackSessionScreen: View {
    let row: HistoryModel.SessionRow

    var body: some View {
        let session = row.session
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(row.date.weekdayDayMonthYear + (session.endedAt == nil ? " · Not finished" : ""))
                    .font(PhoneFont.sub)
                    .foregroundStyle(Theme.text2)
                    .padding(.horizontal, 6)
                tiles
                if let intervals = session.intervalPack?.intervals {
                    SpotFormGroup(title: "Moves") {
                        ForEach(intervals.moves) { move in
                            SpotRow(title: move.name) { SpotValue(text: move.amount, color: Theme.text2) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(Theme.canvas)
        .navigationTitle(row.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var tiles: some View {
        let session = row.session
        let seconds = session.activeSeconds
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            SessionTile(label: "Time", value: seconds.map { SessionScreen.clock(Int($0.rounded())) } ?? "—")
            if let distance = session.distanceMeters {
                SessionTile(label: "Distance", value: Format.distance(distance))
                SessionTile(label: "Pace", value: seconds.flatMap { Format.pace(seconds: $0, meters: distance) }
                    .map { "\($0) /km" } ?? "—")
            }
            if let floors = session.floors {
                SessionTile(label: "Floors", value: "\(floors)")
            }
            if let rounds = session.roundsDone, let intervals = session.intervalPack?.intervals {
                SessionTile(label: "Rounds", value: "\(rounds) of \(intervals.rounds)")
            }
            SessionTile(label: "Avg BPM", value: session.averageHeartRate.map { "\(Int($0.rounded()))" } ?? "—",
                        tint: session.averageHeartRate == nil ? .white : Theme.red)
            SessionTile(label: "Kcal", value: session.energyKcal.map { "\(Int($0.rounded()))" } ?? "—")
            if let effort = session.effort {
                let band = EffortBand(effort)
                SessionTile(label: "Effort", value: "\(effort)", note: band.word, noteColor: band.color)
            } else {
                SessionTile(label: "Effort", value: "—")
            }
        }
    }
}
