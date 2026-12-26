import Foundation
import Speech
import AVFoundation
import Combine

@MainActor
final class SpeechListener: ObservableObject {
    enum Status: Equatable {
        case idle
        case listening
        case denied
        case unavailable
    }

    @Published private(set) var transcript = ""
    @Published private(set) var status: Status = .idle

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTask: Task<Void, Never>?

    static func localeIdentifier(for language: String) -> String {
        let map: [String: String] = [
            "English": "en-US", "Español": "es-ES", "Русский": "ru-RU", "Français": "fr-FR",
            "Deutsch": "de-DE", "Italiano": "it-IT", "Português": "pt-PT", "한국어": "ko-KR",
            "中文": "zh-CN", "日本語": "ja-JP", "العربية": "ar-SA", "हिन्दी": "hi-IN",
            "Українська": "uk-UA", "Türkçe": "tr-TR", "Ελληνικά": "el-GR", "Nederlands": "nl-NL",
            "Polski": "pl-PL", "Svenska": "sv-SE", "Norsk": "nb-NO", "Dansk": "da-DK",
            "Suomi": "fi-FI", "Tiếng Việt": "vi-VN", "Bahasa Indonesia": "id-ID", "ไทย": "th-TH",
            "עברית": "he-IL", "Čeština": "cs-CZ", "Română": "ro-RO", "Magyar": "hu-HU"
        ]
        return map[language] ?? "en-US"
    }

    static func isSupported(language: String) -> Bool {
        SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier(for: language))) != nil
    }

    func start(language: String) async {
        stop()
        transcript = ""
        let speechAuth = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speechAuth == .authorized else {
            status = .denied
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            status = .denied
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: Self.localeIdentifier(for: language))),
              recognizer.isAvailable else {
            status = .unavailable
            return
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            status = .unavailable
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.request = request

        let input = engine.inputNode
        input.removeTap(onBus: 0)
        Self.installTap(on: input, feeding: request)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            stop()
            status = .unavailable
            return
        }
        status = .listening
        armSilenceTimer()

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                guard let self else { return }
                if let text, !text.isEmpty {
                    self.transcript = text
                    self.armSilenceTimer()
                }
                if isFinal || failed {
                    self.stop()
                }
            }
        }
    }

    func stop() {
        silenceTask?.cancel()
        silenceTask = nil
        if engine.isRunning {
            engine.stop()
        }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.finish()
        task = nil
        if status == .listening {
            status = .idle
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
    }

    private func armSilenceTimer() {
        silenceTask?.cancel()
        silenceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled, let self, self.status == .listening, !self.transcript.isEmpty else { return }
            self.stop()
        }
    }

    nonisolated private static func installTap(on input: AVAudioInputNode, feeding request: SFSpeechAudioBufferRecognitionRequest) {
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    static func matches(_ heard: String, target: String) -> Bool {
        let a = normalize(heard)
        let b = normalize(target)
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b || containsWords(a, b) { return true }
        let stripped = normalize(stripArticle(target))
        if !stripped.isEmpty, containsWords(a, stripped) { return true }
        let heardWord = normalize(stripArticle(heard))
        let targetWord = stripped.isEmpty ? b : stripped
        guard heardWord.first == targetWord.first else { return false }
        return similarity(heardWord, targetWord) >= 0.75
    }

    private static func containsWords(_ text: String, _ part: String) -> Bool {
        (" " + text + " ").contains(" " + part + " ")
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func stripArticle(_ text: String) -> String {
        let articles: Set<String> = ["el", "la", "los", "las", "le", "les", "l", "un", "una", "der", "die", "das", "il", "lo", "gli", "o", "a", "os", "as", "the", "de", "het", "en", "ett"]
        let parts = text.split(separator: " ")
        guard parts.count > 1, articles.contains(parts[0].lowercased()) else { return text }
        return parts.dropFirst().joined(separator: " ")
    }

    private static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b)
        guard !x.isEmpty, !y.isEmpty else { return 0 }
        var previous = Array(0...y.count)
        for i in 1...x.count {
            var current = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return 1 - Double(previous[y.count]) / Double(max(x.count, y.count))
    }
}
