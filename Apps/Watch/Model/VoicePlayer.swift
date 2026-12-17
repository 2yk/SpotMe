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
    /// Whether the last line found headphones to play to; nil before there has been one.
    private(set) var reached: Bool?

    @ObservationIgnored private var speaking: Task<Void, Never>?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()

    private static let headphonePorts: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE]

    private init() {}

    func toggleMute() {
        muted.toggle()
        VoiceLog.note(muted ? "muted" : "unmuted")
        if muted { stop() }
    }

    /// A workout ended: the next one starts with the voice on.
    func endWorkout() {
        muted = false
        reached = nil
    }

    /// Says `lines`, then holds the sound for `holding` seconds: what follows within that doesn't stop and start
    /// an audiobook again.
    func say(_ lines: [VoiceLine], holding: TimeInterval = 1.5) {
        guard !muted else { return }
        silence()
        let keys = lines.map(\.key).joined(separator: "+")
        speaking = Task { [weak self] in
            self?.duck(true)
            guard await self?.reachHeadphones(for: keys) == true else {
                // A line cut off by the next one leaves the session to it.
                if !Task.isCancelled { self?.duck(false) }
                return
            }
            for line in lines {
                guard !Task.isCancelled else { return }
                await self?.play(line)
            }
            // Held a moment before the sound is given back: the lines of a countdown come a second apart, and an
            // audiobook would stop and start between each.
            try? await Task.sleep(for: .seconds(holding))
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

    /// Waits for the watch to be playing to headphones. With AirPods on the watch and the iPhone, watchOS can
    /// list only the watch's speaker for a moment after the session opens, so it gets two seconds.
    private func reachHeadphones(for keys: String) async -> Bool {
        var outputs: [AVAudioSessionPortDescription] = []
        for tenth in 0...20 {
            outputs = AVAudioSession.sharedInstance().currentRoute.outputs
            if outputs.contains(where: { Self.headphonePorts.contains($0.portType) }) {
                reached = true
                VoiceLog.note("\(keys): said, \(Self.names(outputs)) after \(tenth * 100) ms")
                return true
            }
            guard tenth < 20 else { break }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return false }
        }
        reached = false
        VoiceLog.note("\(keys): silent, only \(Self.names(outputs))")
        return false
    }

    private static func names(_ outputs: [AVAudioSessionPortDescription]) -> String {
        outputs.isEmpty ? "no output" : outputs.map(\.portType.rawValue).joined(separator: ",")
    }

    private func play(_ line: VoiceLine) async {
        if let url = Bundle.main.url(forResource: line.key, withExtension: "m4a"),
           let clip = try? AVAudioPlayer(contentsOf: url) {
            player = clip
            if !clip.play() { VoiceLog.note("\(line.key): the clip didn't play") }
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
            VoiceLog.note("Audio session: \(error.localizedDescription)")
        }
    }
}
