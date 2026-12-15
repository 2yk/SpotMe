import AVFoundation
import OSLog
import RepCoachCore

/// Says the workout's lines over whatever the watch is playing: each line's clip from the app (Cues/<key>.m4a),
/// or Apple's voice for a line with no clip. A new line stops the one being said.
@MainActor
final class VoicePlayer {
    static let shared = VoicePlayer()

    private var speaking: Task<Void, Never>?
    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()

    func say(_ lines: [VoiceLine]) {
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
            Logger(subsystem: "com.yeshu.RepCoach", category: "voice")
                .error("Audio session: \(error.localizedDescription)")
        }
    }
}
