import SwiftUI

/// Mutes or unmutes the voice for the workout under way. Not shown when Voice cues is off on the iPhone.
/// Without headphones the voice is silent whatever this says, and the icon says so (a tile says it in words).
struct VoiceButton: View {
    enum Style { case round, tile }

    let style: Style
    private let voice = VoicePlayer.shared

    var body: some View {
        Button { voice.toggleMute() } label: {
            switch style {
            case .round: round
            case .tile: tile
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Voice")
        .accessibilityValue(title)
        .onAppear { voice.refreshRoute() }
    }

    private var title: String {
        if voice.muted { return "Voice off" }
        return voice.headphones ? "Voice on" : "Headphones only"
    }

    private var symbol: String {
        if voice.muted { return "speaker.slash.fill" }
        return voice.headphones ? "speaker.wave.2.fill" : "headphones"
    }

    private var tint: Color {
        if voice.muted { return Theme.amber }
        return voice.headphones ? Theme.volt : Theme.text2
    }

    /// A small round button, for a header with no room for a label. The state is in the icon.
    private var round: some View {
        Image(systemName: symbol)
            .font(.system(size: pt(13), weight: .bold))
            .foregroundStyle(tint)
            .frame(width: pt(28), height: pt(28))
            .background(Circle().fill(Theme.raised))
    }

    /// A button like the others on the page, with its state in the icon.
    private var tile: some View {
        VStack(spacing: pt(2)) {
            Image(systemName: symbol)
                .font(.system(size: pt(17), weight: .bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: pt(40))
                .background(RoundedRectangle(cornerRadius: pt(17), style: .continuous).fill(tint.opacity(0.18)))
            Text(title).role(.detail.weight(.semibold).size(12), .white).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}
