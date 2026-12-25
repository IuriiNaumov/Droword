import SwiftUI

enum TTSPlayer {
    private static var activeTask: Task<Void, Never>?
    private static var holdGeneration = 0

    static func canPlay(word: String, online: Bool, language: String? = nil) -> Bool {
        online || AudioManager.shared.hasCachedAudio(for: word, language: language)
    }

    static func prefetch(_ word: String, language: String? = nil) {
        let text = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        Task { @MainActor in
            AudioManager.shared.prefetch(text: text, language: language)
        }
    }

    static func play(
        word: String,
        language: String? = nil,
        isPremium: Bool,
        onNeedsPremium: @escaping () -> Void,
        onNeedsNetwork: (() -> Void)? = nil,
        onUsedLastFree: (() -> Void)? = nil,
        onPlayingChanged: @escaping (Bool) -> Void
    ) {
        guard canPlay(word: word, online: NetworkMonitor.shared.isConnected, language: language) else {
            onNeedsNetwork?()
            return
        }
        guard isPremium || DailyLimitsManager.canPlayTTS(for: word) else {
            onNeedsPremium()
            return
        }
        let usedLastFree = recordUse(word: word, isPremium: isPremium)

        activeTask?.cancel()
        holdGeneration += 1
        let generation = holdGeneration

        activeTask = Task {
            Haptics.selection()
            await MainActor.run { onPlayingChanged(true) }
            defer {
                Task { @MainActor in
                    if usedLastFree { onUsedLastFree?() }
                    guard generation == holdGeneration else { return }
                    onPlayingChanged(false)
                }
            }
            do {
                try await withTaskCancellationHandler {
                    try await AudioManager.shared.playAndWait(text: word, language: language)
                } onCancel: {
                    Task { @MainActor in
                        AudioManager.shared.stopPlayback()
                    }
                }
            } catch {
                #if DEBUG
                print("⚠️ Audio playback failed for '\(word)': \(error.localizedDescription)")
                #endif
            }
        }
    }

    static func beginHold(
        word: String,
        language: String? = nil,
        isPremium: Bool,
        onNeedsPremium: @escaping () -> Void,
        onNeedsNetwork: (() -> Void)? = nil,
        onUsedLastFree: (() -> Void)? = nil,
        onPlayingChanged: @escaping (Bool) -> Void
    ) {
        guard canPlay(word: word, online: NetworkMonitor.shared.isConnected, language: language) else {
            onNeedsNetwork?()
            return
        }
        guard isPremium || DailyLimitsManager.canPlayTTS(for: word) else {
            onNeedsPremium()
            return
        }
        let usedLastFree = recordUse(word: word, isPremium: isPremium)

        activeTask?.cancel()
        holdGeneration += 1
        let generation = holdGeneration
        Haptics.softTap()

        activeTask = Task {
            await MainActor.run { onPlayingChanged(true) }
            defer {
                Task { @MainActor in
                    if usedLastFree { onUsedLastFree?() }
                    guard generation == holdGeneration else { return }
                    onPlayingChanged(false)
                }
            }
            do {
                try await withTaskCancellationHandler {
                    try await AudioManager.shared.playAndWait(text: word, language: language)
                } onCancel: {
                    Task { @MainActor in
                        AudioManager.shared.stopPlayback()
                    }
                }
            } catch {
                #if DEBUG
                print("⚠️ Hold TTS failed for '\(word)': \(error.localizedDescription)")
                #endif
            }
        }
    }

    private static func recordUse(word: String, isPremium: Bool) -> Bool {
        guard !isPremium else { return false }
        let before = DailyLimitsManager.ttsRemaining
        DailyLimitsManager.recordTTS(for: word)
        return before > 0 && DailyLimitsManager.ttsRemaining == 0
    }

    static func endHold(onPlayingChanged: @escaping (Bool) -> Void) {
        holdGeneration += 1
        activeTask?.cancel()
        activeTask = nil
        Task { @MainActor in
            AudioManager.shared.stopPlayback()
            onPlayingChanged(false)
        }
    }
}
