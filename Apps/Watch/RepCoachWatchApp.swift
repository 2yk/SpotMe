import SwiftUI
import SwiftData
import WatchKit
import HealthKit
import RepCoachCore

@main
struct RepCoachWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var app: AppModel
    @State private var workout: WorkoutModel
    @State private var sync: WatchSync
    @State private var packs: PackWorkoutModel

    init() {
        let app = AppModel()
        let workout = WorkoutModel(today: app.today)
        let sync = WatchSync(today: app.today, settings: app.settings)
        let packs = PackWorkoutModel(today: app.today)
        packs.onSessionFinished = { [weak sync] session in
            sync?.send(session)
            sync?.applyPendingIfIdle()
            sync?.sendStatus()
        }
        packs.onSessionDiscarded = { [weak sync] id in sync?.sessionDiscarded(id) }
        packs.onStartAttempted = { [weak sync] in sync?.sendStatus() }
        sync.isBusy = { [weak workout, weak packs] in (workout?.canFinish ?? false) || (packs?.isRunning ?? false) }
        sync.healthAccess = { [weak workout] in
            guard LaunchOptions.healthKit, let health = workout?.health, health.isAvailable else { return nil }
            return health.access
        }
        workout.onSessionFinished = { [weak sync] session in
            sync?.send(session)
            sync?.applyPendingIfIdle()
            sync?.sendStatus()
        }
        workout.onSessionDiscarded = { [weak sync] id in sync?.sessionDiscarded(id) }
        workout.onStartAttempted = { [weak sync] in sync?.sendStatus() }
        app.today.onSwapsChanged = { [weak sync] _ in sync?.swapsMade() }
        app.today.onRefresh = { [weak today = app.today, weak workout] in
            if let today, let workout { ComplicationPublisher.publish(today: today, workout: workout) }
        }
        sync.onSwapsReceived = { [weak workout] in workout?.swapsChanged() }
        sync.activate()
        _app = State(initialValue: app)
        _workout = State(initialValue: workout)
        _sync = State(initialValue: sync)
        _packs = State(initialValue: packs)
    }

    var body: some Scene {
        WindowGroup {
            TodayView()
                .dimmedRoot()
                .environment(app.today)
                .environment(app.settings)
                .environment(workout)
                .environment(workout.health)
                .environment(packs)
        }
        .modelContainer(app.container)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            app.today.wake()
            sync.catchUp()
        }
    }
}

/// The phone's Start workout (HealthKit's `startWatchApp`) arrives as a workout configuration before there is a
/// screen to show; Today picks the request up when it appears, or at once if it already is.
@MainActor @Observable
final class StartRequests {
    static let shared = StartRequests()
    var pending = false
}

final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    /// The iPhone asked for the day's workout to start: the same as the complication's start link.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in StartRequests.shared.pending = true }
    }

    /// The system relaunched the app while a workout was running: pick it back up.
    func handleActiveWorkoutRecovery() {
        Task { @MainActor in await HealthWorkout.shared.recover() }
    }
}
