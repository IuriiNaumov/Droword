import SwiftUI

struct UseWordsSessionView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var network = NetworkMonitor.shared

    let words: [StoredWord]

    private enum Step: Equatable {
        case say(Int)
        case write(Int)
        case done
    }

    @State private var steps: [Step] = []
    @State private var index = 0
    @StateObject private var listener = SpeechListener()
    @State private var spokenResult: Bool?
    @State private var sentence = ""
    @State private var checking = false
    @State private var check: SentenceCheck?
    @State private var checkFailed = false
    @State private var burst = 0
    @FocusState private var sentenceFocused: Bool

    private var step: Step { steps.indices.contains(index) ? steps[index] : .done }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if step != .done {
                    progress
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                }

                Group {
                    switch step {
                    case .say(let i): sayStep(words[i])
                    case .write(let i): writeStep(words[i])
                    case .done: doneStep
                    }
                }
                .id(index)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(x: 30)),
                    removal: .opacity.combined(with: .offset(x: -30))
                ))
            }
            .iPadContentWidth(600)
            .background(themeStore.appBg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear(perform: buildSteps)
        .onDisappear { listener.stop() }
        .onChange(of: listener.status) { _, status in
            guard status == .idle, case .say(let i) = step, !listener.transcript.isEmpty, spokenResult == nil else { return }
            grade(listener.transcript, target: words[i].word)
        }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(steps.indices.filter { steps[$0] != .done }, id: \.self) { i in
                Capsule()
                    .fill(i <= index ? themeStore.mainAccentColor : themeStore.dividerColor)
                    .frame(height: 6)
            }
        }
    }

    private func buildSteps() {
        guard steps.isEmpty else { return }
        var built: [Step] = []
        if SpeechListener.isSupported(language: languageStore.learningLanguage) {
            built += words.indices.map { Step.say($0) }
        }
        if network.isConnected, let first = words.indices.first {
            built.append(.write(first))
        }
        built.append(.done)
        steps = built
    }

    // MARK: Say

    private func sayStep(_ word: StoredWord) -> some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        Text("Say it aloud")
                            .font(themeStore.bold(22))
                            .foregroundStyle(themeStore.mainText)
                        Text("How do you say this in \(languageStore.learningLanguage)?")
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                    }

                    Text(word.translation ?? word.word)
                        .font(themeStore.semibold(28))
                        .foregroundStyle(themeStore.mainText)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 8)

                    micButton(word)

                    sayFeedback(word)
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .frame(maxWidth: .infinity)
            }

            VStack(spacing: DesignSpacing.buttonGap) {
                if spokenResult != nil || listener.status == .denied || listener.status == .unavailable {
                    Button { next() } label: {
                        Text("Continue").duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                } else {
                    Button {
                        listener.stop()
                        spokenResult = false
                    } label: {
                        Text("Can't say it now").duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func micButton(_ word: StoredWord) -> some View {
        let listening = listener.status == .listening
        return Button {
            if listening {
                listener.stop()
            } else {
                Haptics.buttonPress()
                spokenResult = nil
                Task { await listener.start(language: languageStore.learningLanguage) }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(themeStore.mainAccentColor.opacity(listening ? 0.18 : 0.1))
                    .frame(width: 132, height: 132)
                    .scaleEffect(listening ? 1.08 : 1)
                    .animation(listening ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default, value: listening)
                Circle()
                    .fill(themeStore.mainAccentColor)
                    .frame(width: 92, height: 92)
                Image(systemName: listening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
            }
            .background {
                StarBurst(trigger: burst, radius: 90, starSize: 16, ringColor: themeStore.mainAccentColor)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(spokenResult == true)
        .accessibilityLabel(Text(listening ? "Stop" : "Speak"))
    }

    @ViewBuilder
    private func sayFeedback(_ word: StoredWord) -> some View {
        switch listener.status {
        case .denied:
            feedbackText(String(localized: "Turn on the microphone and speech recognition for Droword in Settings to practice speaking."))
        case .unavailable:
            feedbackText(String(localized: "Speech recognition isn't available right now."))
        default:
            VStack(spacing: 10) {
                if listener.status == .listening {
                    Text(listener.transcript.isEmpty ? String(localized: "Listening…") : listener.transcript)
                        .font(themeStore.medium(17))
                        .foregroundStyle(themeStore.secondaryText)
                } else if let result = spokenResult {
                    resultBadge(correct: result, title: result
                        ? String(localized: "Sounds right!")
                        : String(localized: "Almost. Here's the word:"))
                    Text(word.word)
                        .font(themeStore.semibold(24))
                        .foregroundStyle(themeStore.mainText)
                    if !listener.transcript.isEmpty, !result {
                        Text("Heard: \(listener.transcript)")
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                    if !result {
                        Button {
                            spokenResult = nil
                            Task { await listener.start(language: languageStore.learningLanguage) }
                        } label: {
                            Text("Try again")
                                .font(themeStore.semibold(15))
                                .foregroundStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Text("Tap the mic and say the word")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                }
            }
            .multilineTextAlignment(.center)
        }
    }

    private func grade(_ heard: String, target: String) {
        let ok = SpeechListener.matches(heard, target: target)
        spokenResult = ok
        if ok {
            burst += 1
            Haptics.quizCorrect(streak: 1)
        } else {
            Haptics.quizWrong()
        }
    }

    // MARK: Write

    private func writeStep(_ word: StoredWord) -> some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Use it in a sentence")
                            .font(themeStore.bold(22))
                            .foregroundStyle(themeStore.mainText)
                        Text("Write one short sentence with this word. Your tutor checks it.")
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(word.word.displayCapitalized)
                            .font(themeStore.semibold(24))
                            .foregroundStyle(themeStore.mainText)
                        if let translation = word.translation, !translation.isEmpty {
                            Text(translation)
                                .font(themeStore.medium(17))
                                .foregroundStyle(themeStore.secondaryText)
                        }
                    }

                    FormTextField(
                        title: String(localized: "Your sentence"),
                        text: $sentence,
                        maxLength: 200,
                        status: check.map { $0.passed ? .correct : .wrong } ?? .normal,
                        isDisabled: check != nil || checking,
                        submitLabel: .done,
                        onSubmit: { submitSentence(word) },
                        externalFocus: $sentenceFocused
                    )

                    if let check {
                        VStack(alignment: .leading, spacing: 10) {
                            resultBadge(correct: check.passed, title: check.passed
                                ? String(localized: "Nice sentence!")
                                : String(localized: "Here's a smoother way:"))
                            if !check.passed {
                                Text(check.corrected)
                                    .font(themeStore.medium(17))
                                    .foregroundStyle(themeStore.mainText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !check.note.isEmpty {
                                Text(check.note)
                                    .font(themeStore.regular(15))
                                    .foregroundStyle(themeStore.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cleanCard(themeStore: themeStore)
                    } else if checkFailed {
                        feedbackText(String(localized: "Couldn't check it right now. Try again in a moment."))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
            }

            VStack(spacing: DesignSpacing.buttonGap) {
                if check != nil {
                    Button { next() } label: {
                        Text("Continue").duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                } else {
                    let empty = sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button { submitSentence(word) } label: {
                        Group {
                            if checking {
                                ProgressView().tint(.white)
                            } else {
                                Text("Check")
                            }
                        }
                        .duo3DStyle(themeStore.mainAccentColor, isDisabled: empty)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .disabled(empty || checking)

                    Button { next() } label: {
                        Text("Skip").duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .onAppear { sentenceFocused = true }
    }

    private func submitSentence(_ word: StoredWord) {
        let text = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !checking, check == nil else { return }
        sentenceFocused = false
        checking = true
        checkFailed = false
        Task { @MainActor in
            do {
                let result = try await ClaudeCheckSentence.check(
                    word: word.word,
                    translation: word.translation,
                    sentence: text,
                    learningLanguage: languageStore.learningLanguage,
                    nativeLanguage: languageStore.nativeLanguage
                )
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { check = result }
                if result.passed {
                    Haptics.quizCorrect(streak: 2)
                } else {
                    Haptics.quizAlmost()
                }
            } catch {
                checkFailed = true
                Haptics.warning()
            }
            checking = false
        }
    }

    // MARK: Done

    private var doneStep: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 14) {
                SoftCoverHero(systemName: "star.fill", color: themeStore.iconAccent)
                    .background {
                        StarBurst(trigger: burst, radius: 110, starSize: 18, ringColor: themeStore.mainAccentColor)
                    }
                Text("Bonus done!")
                    .font(themeStore.display(32))
                    .foregroundStyle(themeStore.mainText)
                Text("Saying and using words is how they stick for real.")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("Done").duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .onAppear {
            StudyActivityStore.shared.recordStudy()
            Haptics.success()
            burst += 1
        }
    }

    // MARK: Shared

    private func resultBadge(correct: Bool, title: String) -> some View {
        HStack(spacing: 6) {
            StatusMark(kind: correct ? .correct : .wrong, tint: correct ? themeStore.successStrong : themeStore.errorStrong)
            Text(title)
                .font(themeStore.bold(16))
                .foregroundStyle((correct ? themeStore.successStrong : themeStore.errorStrong).inkTone)
        }
    }

    private func feedbackText(_ text: String) -> some View {
        Text(text)
            .font(themeStore.regular(15))
            .foregroundStyle(themeStore.secondaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func next() {
        listener.stop()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            spokenResult = nil
            sentence = ""
            check = nil
            checkFailed = false
            index += 1
        }
    }
}

#Preview {
    UseWordsSessionView(words: [
        StoredWord(word: "la mariposa", type: "noun", translation: "бабочка", example: nil, fromLanguage: "Español", toLanguage: "Русский"),
        StoredWord(word: "la orilla", type: "noun", translation: "берег", example: nil, fromLanguage: "Español", toLanguage: "Русский")
    ])
    .environmentObject(WordsStore())
    .environmentObject(LanguageStore())
    .environmentObject(ThemeStore())
}
