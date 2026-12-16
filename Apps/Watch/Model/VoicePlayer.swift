import AVFoundation
import Observation
import OSLog
import RepCoachCore

/// Says the workout's lines over whatever the watch is playing: each line's clip from the app (Cues/<key>.m4a),
/// or Apple's voice for a line with no clip. A new line stops the one being said.
///
/// It speaks to headphones only: the watch's own speaker stays silent. And it can be muted for the workout
/// under way, from the controls page.
@MainActor @Observable
final class VoicePlayer {
    static let shared = VoicePlayer()

    /// Muted from the controls page. Lasts until the workout ends.
    private(set) var muted = false
    /// The watch is playing to headphones (wired or Bluetooth), as of the last look.
    private(set) var headphones = false

    @ObservationIgnored private var speaking: Task<Void, Never>?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()

    private static let headphonePorts: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
    private static let log = Logger(subsystem: "com.yeshu.RepCoach", category: "voice")

    private init() {
        refreshRoute()
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshRoute() }
        }
    }

    /// Looks at where the watch is playing to now.
    func refreshRoute() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let now = outputs.contains { Self.headphonePorts.contains($0.portType) }
        if now != headphones {
            Self.log.info("Output now \(outputs.map(\.portType.rawValue).joined(separator: ","), privacy: .public)")
        }
        headphones = now
    }

    func toggleMute() {
        muted.toggle()
        if muted { stop() }
    }

    /// A workout ended: the next one starts with the voice on.
    func endWorkout() {
        muted = false
    }

    func say(_ lines: [VoiceLine]) {
        // Checked as the line is due, so a line scheduled before the mute or before the headphones came off
        // stays unsaid.
        refreshRoute()
        guard !muted, headphones else { return }
        silence()
        speaking = Task { [weak self] in
            self?.duck(true)
            for line in lines {
                guard !Task.isCancelled else { return }
                await self?.play(line)
            }
            // Held a moment before the sound is given back: the lines of a countdown come a second apart, and an
            // audiobook would stop and start between each.
            try? await Task.sleep(for: .seconds(1.5))
            // A line cut off by the next one leaves the music down for it.
            guard !Task.isCancelled else { return }
            self?.duck(false)
        }
    }

    func stop() {
        silence()
        duck(false)
    }

    private func silence() {
        speaking?.cancel()
        speaking = nil
        player?.stop()
        player = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func play(_ line: VoiceLine) async {
        if let url = Bundle.main.url(forResource: line.key, withExtension: "m4a"),
           let clip = try? AVAudioPlayer(contentsOf: url) {
            player = clip
            clip.play()
            try? await Task.sleep(for: .seconds(clip.duration + 0.15))
        } else {
            synthesizer.speak(AVSpeechUtterance(string: line.words))
            repeat {
                try? await Task.sleep(for: .milliseconds(100))
            } while synthesizer.isSpeaking && !Task.isCancelled
        }
    }

    /// Takes the audio session while something is said: music on the watch drops and comes back, and spoken audio
    /// (an audiobook, a podcast) pauses and carries on.
    private func duck(_ on: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            if on {
                try session.setCategory(.playback, mode: .voicePrompt,
                                        options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
                try session.setActive(true)
            } else {
                try session.setActive(false, options: .notifyOthersOnDeactivation)
            }
        } catch {
            Self.log.error("Audio session: \(error.localizedDescription)")
        }
    }
}
