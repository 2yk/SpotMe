import Foundation
import WidgetKit
import RepCoachCore

/// Tells the Start workout complication where today's session stands: Start workout, the next item, or Done. The
/// complication reads it from the app group; it is only asked to redraw when the state changed.
@MainActor
enum ComplicationPublisher {
    static func publish(today: TodayModel, workout: WorkoutModel) {
        // Which workout is on which weekday, when the user has rearranged them: the complication follows it.
        if ComplicationState.saveSchedule(today.planEdits.schedule) { WidgetCenter.shared.reloadTimelines(ofKind: "StartWorkout") }
        // The complication is about the calendar day's plan day, not another day picked in the app, and about the
        // gym workout or the day's small packs, not a list beside them.
        let progress = today.progress
        guard today.isToday, !today.isOffDay, progress.total > 0 else { return }
        let started = workout.isRunning || progress.started
        // A split day is done when every session of it is, its run and circuit included.
        let finished = today.isSplit ? today.nextPackName == nil : progress.finished
        let phase: ComplicationState.Phase = finished ? .finished : started ? .running : .notStarted
        let next = today.activityPack?.name ?? today.queue.upNext.map(\.name).joined(separator: " + ")
        let state = ComplicationState(
            date: SwapMarks.stamp(.now, calendar: today.calendar), phase: phase,
            next: phase == .running && !next.isEmpty ? next : nil, done: progress.done, total: progress.total)
        if state.save() { WidgetCenter.shared.reloadTimelines(ofKind: "StartWorkout") }
    }
}
