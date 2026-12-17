import Foundation
import OSLog
import RepCoachCore

/// The last few hundred things the voice did, and where the sound went: kept in the watch's app group, so that
/// "I heard nothing" can be looked into afterwards (it comes off the watch with the store, by `devicectl`).
enum VoiceLog {
    private static let logger = Logger(subsystem: "com.yeshu.RepCoach", category: "voice")
    private static let limit = 32_000

    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ComplicationState.groupId)?
            .appending(path: "Library/Application Support/voice.log")
    }

    static func note(_ text: String) {
        logger.info("\(text, privacy: .public)")
        guard let file else { return }
        var log = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        log += "\(Date.now.formatted(.iso8601.timeZone(separator: .colon))) \(text)\n"
        // Trimmed to its newer half once it grows past the limit.
        if log.utf8.count > limit {
            let lines = log.split(separator: "\n")
            log = lines.suffix(lines.count / 2).joined(separator: "\n") + "\n"
        }
        try? log.write(to: file, atomically: true, encoding: .utf8)
    }
}
