import SwiftUI

struct WordSpeakButton: View {
    let text: String
    var language: String? = nil

    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(DailyLimitsManager.ttsKey) private var ttsUsedToday: Int = 0
    @ObservedObject private var network = NetworkMonitor.shared
    @State private var isPlaying = false
    @State private var limitKind: DailyLimitKind?
    @State private var limitPending = false

    var body: some View {
        Button(action: play) {
            SoundWavesView(isPlaying: isPlaying, locked: locked)
                .frame(width: 28, height: 28)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(canPlay ? 1 : 0.35)
        .disabled(!canPlay)
        .accessibilityLabel(Text("Play pronunciation"))
        .dailyLimitCover($limitKind)
        .onChange(of: limitPending) { _, pending in
            guard pending else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.6))
                var waited = 0
                while isPlaying, waited < 40 {
                    try? await Task.sleep(for: .seconds(0.25))
                    waited += 1
                }
                guard limitPending else { return }
                limitPending = false
                limitKind = .voice
            }
        }
    }

    private var locked: Bool {
        _ = ttsUsedToday
        return DailyLimitsManager.isTTSLocked(for: text, isPremium: isPremium)
    }

    private var canPlay: Bool {
        TTSPlayer.canPlay(word: text, online: network.isConnected, language: language)
    }

    private func play() {
        guard !locked else {
            Haptics.softTap()
            limitKind = .voice
            return
        }
        TTSPlayer.play(
            word: text,
            language: language,
            isPremium: isPremium,
            onNeedsPremium: { limitKind = .voice },
            onUsedLastFree: { limitPending = true },
            onPlayingChanged: { isPlaying = $0 }
        )
    }
}
