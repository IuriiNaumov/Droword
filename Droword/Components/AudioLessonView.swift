import SwiftUI
import AVFoundation
import MediaPlayer
import Combine

@MainActor
final class AudioLessonPlayer: ObservableObject {
    enum Phase: Equatable {
        case preparing
        case word
        case thinking
        case answer
        case finished
        case failed
    }

    struct Item: Equatable {
        let word: String
        let translation: String
        let nativeLanguage: String
        var language: String? = nil
    }

    @Published private(set) var items: [Item] = []
    @Published private(set) var index = 0
    @Published private(set) var phase: Phase = .preparing
    @Published private(set) var isPaused = false
    @Published private(set) var prepared = 0

    static let thinkSeconds: Double = 3

    private var task: Task<Void, Never>?
    private var keepAlive: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    private var speechDelegate: SpeechFinishDelegate?

    func start(items: [Item]) {
        self.items = items
        index = 0
        phase = .preparing
        configureRemoteCommands()
        task = Task { await run() }
    }

    func togglePause() {
        isPaused.toggle()
        if isPaused {
            AudioManager.shared.stopPlayback()
            synthesizer.stopSpeaking(at: .immediate)
        }
        updateNowPlaying()
    }

    func stop() {
        task?.cancel()
        task = nil
        AudioManager.shared.stopPlayback()
        synthesizer.stopSpeaking(at: .immediate)
        keepAlive?.stop()
        keepAlive = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
    }

    private func run() async {
        for item in items {
            guard !Task.isCancelled else { return }
            _ = try? await AudioManager.shared.fetchTTS(for: item.word, language: item.language)
            prepared += 1
        }
        guard !Task.isCancelled else { return }
        guard !items.isEmpty else {
            phase = .failed
            return
        }
        await startKeepAlive()

        while index < items.count {
            guard !Task.isCancelled else { return }
            let item = items[index]
            updateNowPlaying()

            phase = .word
            await waitWhilePaused()
            try? await AudioManager.shared.playAndWait(text: item.word, language: item.language)

            phase = .thinking
            await sleep(Self.thinkSeconds)

            phase = .answer
            await waitWhilePaused()
            await speak(item.translation, language: item.nativeLanguage)
            await sleep(0.7)
            await waitWhilePaused()
            try? await AudioManager.shared.playAndWait(text: item.word, language: item.language)
            await sleep(1.4)

            guard !Task.isCancelled else { return }
            if index + 1 < items.count {
                index += 1
            } else {
                break
            }
        }
        guard !Task.isCancelled else { return }
        phase = .finished
        StudyActivityStore.shared.recordStudy()
        keepAlive?.stop()
        keepAlive = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func waitWhilePaused() async {
        while isPaused && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    private func sleep(_ seconds: Double) async {
        var left = seconds
        while left > 0 && !Task.isCancelled {
            await waitWhilePaused()
            try? await Task.sleep(for: .milliseconds(100))
            left -= 0.1
        }
    }

    private func speak(_ text: String, language: String) async {
        guard !text.isEmpty, !Task.isCancelled else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: SpeechLocale.localeIdentifier(for: language))
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let delegate = SpeechFinishDelegate { continuation.resume() }
            speechDelegate = delegate
            synthesizer.delegate = delegate
            synthesizer.speak(utterance)
        }
        speechDelegate = nil
    }

    private func startKeepAlive() async {
        guard keepAlive == nil, let data = Self.silentWAV(seconds: 1) else { return }
        try? await AudioSessionGate.activate(.playback)
        keepAlive = try? await AudioSessionGate.makePlayer(data: data)
        keepAlive?.numberOfLoops = -1
        keepAlive?.volume = 0
        keepAlive?.play()
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPaused == true { self?.togglePause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPaused == false { self?.togglePause() } }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePause() }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard index < items.count else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: items[index].word,
            MPMediaItemPropertyArtist: "Droword",
            MPNowPlayingInfoPropertyPlaybackRate: isPaused ? 0.0 : 1.0
        ]
        if let artwork = Self.appIconArtwork() {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private static func appIconArtwork() -> MPMediaItemArtwork? {
        let style = AppIconChanger.currentStyle
        guard let image = UIImage(named: style.alternateIconName ?? "AppIconChristmas") ?? UIImage(named: "AppIconChristmas") else { return nil }
        return MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private static func silentWAV(seconds: Double) -> Data? {
        let sampleRate: UInt32 = 8000
        let samples = UInt32(Double(sampleRate) * seconds)
        let dataSize = samples * 2
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + dataSize))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(sampleRate)
        append(sampleRate * 2)
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        append(dataSize)
        data.append(Data(count: Int(dataSize)))
        return data
    }
}

private final class SpeechFinishDelegate: NSObject, AVSpeechSynthesizerDelegate {
    private var onFinish: (() -> Void)?

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    private func finish() {
        let callback = onFinish
        onFinish = nil
        callback?()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finish()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finish()
    }
}

struct AudioLessonView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false

    let words: [StoredWord]

    @StateObject private var player = AudioLessonPlayer()
    @State private var skippedForLimit = 0
    @State private var started = false

    var body: some View {
        NavigationStack {
            ZStack {
                themeStore.appBg.ignoresSafeArea()
                lessonBody
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear(perform: begin)
        .onDisappear { player.stop() }
    }

    private var lessonBody: some View {
        VStack(spacing: 0) {
            if !player.items.isEmpty, player.phase != .preparing {
                progress
                    .padding(.horizontal, DesignSpacing.screenInset)
                    .padding(.top, 12)
            }

            Spacer(minLength: 20)
            content
                .padding(.horizontal, DesignSpacing.screenInset)
            Spacer(minLength: 20)

            footer
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.bottom, 16)
        }
    }

    private var progress: some View {
        HStack(spacing: 4) {
            ForEach(player.items.indices, id: \.self) { i in
                Capsule()
                    .fill(i <= player.index ? themeStore.mainAccentColor : themeStore.mainAccentColor.opacity(0.15))
                    .frame(height: 5)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch player.phase {
        case .preparing:
            VStack(spacing: 16) {
                SoftCoverHero(systemName: "headphones", color: themeStore.iconAccent, iconScale: 1)
                Text("Listen with headphones")
                    .font(themeStore.display(30))
                    .foregroundStyle(themeStore.mainText)
                    .multilineTextAlignment(.center)
                Text("I say a word, you answer in your head, then I say the meaning. Lock the screen if you like.")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
                ProgressView(value: Double(player.prepared), total: Double(max(1, player.items.count)))
                    .tint(themeStore.mainAccentColor)
                    .padding(.top, 8)
                    .opacity(player.items.isEmpty ? 0 : 1)
            }
        case .word, .thinking, .answer:
            if player.index < player.items.count {
                let item = player.items[player.index]
                VStack(spacing: 14) {
                    Text(verbatim: item.word)
                        .font(themeStore.display(40))
                        .foregroundStyle(themeStore.mainText)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                    Group {
                        if player.phase == .answer {
                            Text(verbatim: item.translation)
                                .font(themeStore.medium(22))
                                .foregroundStyle(themeStore.mainText)
                        } else if player.phase == .thinking {
                            Text("What does it mean?")
                                .font(themeStore.regular(18))
                                .foregroundStyle(themeStore.secondaryText)
                        } else {
                            Text(" ")
                                .font(themeStore.regular(18))
                        }
                    }
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
                }
                .animation(.easeInOut(duration: 0.25), value: player.phase)
            }
        case .finished:
            VStack(spacing: 16) {
                SoftCoverHero(systemName: "star.fill", color: themeStore.iconAccent, iconScale: 1)
                Text("Nice listening!")
                    .font(themeStore.display(30))
                    .foregroundStyle(themeStore.mainText)
                Text("You went through \(player.items.count) words by ear.")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
                if skippedForLimit > 0 {
                    Text("A few words were left out: today's free voice plays ran out.")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }
        case .failed:
            VStack(spacing: 16) {
                SoftCoverHero(systemName: "speaker.slash", color: themeStore.iconAccent, iconScale: 1)
                Text("Nothing to play yet")
                    .font(themeStore.display(30))
                    .foregroundStyle(themeStore.mainText)
                Text("Today's free voice plays ran out or you're offline. Try again later or get PRO.")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        switch player.phase {
        case .word, .thinking, .answer:
            Button {
                Haptics.softTap()
                player.togglePause()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: player.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text(player.isPaused ? "Resume" : "Pause")
                }
                .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
        case .finished, .failed:
            Button {
                Haptics.softTap()
                dismiss()
            } label: {
                Text("Close")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
        case .preparing:
            EmptyView()
        }
    }

    private func begin() {
        guard !started else { return }
        started = true
        var items: [AudioLessonPlayer.Item] = []
        var skipped = 0
        for word in words {
            guard let translation = word.translation, !translation.isEmpty else { continue }
            let online = NetworkMonitor.shared.isConnected
            guard TTSPlayer.canPlay(word: word.word, online: online) else {
                skipped += 1
                continue
            }
            if !isPremium {
                guard DailyLimitsManager.canPlayTTS(for: word.word) else {
                    skipped += 1
                    continue
                }
                DailyLimitsManager.recordTTS(for: word.word)
            }
            items.append(.init(word: word.word, translation: translation, nativeLanguage: languageStore.nativeLanguage, language: word.fromLanguage))
        }
        skippedForLimit = skipped
        player.start(items: items)
    }
}
