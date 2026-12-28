import NaturalLanguage
import SwiftUI

struct PathStepView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore
    @ObservedObject private var path = LearningPathStore.shared
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let step: PathStep
    var onClose: () -> Void

    private enum Phase: Hashable {
        case loading
        case failed
        case limit
        case intro
        case dialog
        case exercise(Int)
        case question
        case done
    }

    @State private var phase: Phase = .loading
    @State private var content: StepContent?
    @State private var correctCount = 0
    @State private var startedAt = Date()
    @State private var options: [String] = []

    @State private var choice: String?
    @State private var typed = ""
    @State private var typedStatus: FormTextFieldStatus = .normal
    @State private var pool: [SentenceChip] = []
    @State private var picked: [SentenceChip] = []
    @State private var answered = false
    @State private var answeredRight = false
    @State private var panelTitle = ""
    @FocusState private var fieldFocused: Bool

    @State private var answerText = ""
    @State private var checking = false
    @State private var check: AnswerCheck?
    @State private var checkFailed = false

    @State private var streak = 0
    @State private var results: [Bool] = []
    @State private var shakeOffset: CGFloat = 0
    @State private var hintShown = false
    @State private var hintText = ""
    @State private var correctFeedback: String?
    @State private var rewardID = 0
    @State private var showsReward = false
    @State private var streakScale: CGFloat = 1
    @State private var answerBurst = 0

    @State private var shownTranslations: Set<Int> = []
    @State private var addedWords: Set<String> = []
    @State private var burst = 0
    @State private var playingText: String?
    @AppStorage(DailyLimitsManager.ttsKey) private var ttsUsedToday: Int = 0

    var body: some View {
        CenteredPage(centered: isCentered) {
            header
        } content: {
            body(for: phase)
                .id(phase)
                .transition(.asymmetric(
                    insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.12)),
                    removal: .identity
                ))
        }
        .scrollDismissesKeyboard(.interactively)
        .environment(\.quizCorrectFeedback, correctFeedback)
        .environment(\.quizFeedbackInPanel, true)
        .solidTopEdge(themeStore.appBg)
        .background(themeStore.appBg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Group {
                if case .exercise = phase, answered {
                    QuizAnswerPanel(
                        outcome: answeredRight ? (typedStatus == .almost ? .almost : .correct) : .wrong,
                        title: panelTitle,
                        onContinue: { advance(from: phase) }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    footer
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: answered)
        }
        .task { await load() }
    }

    private var exercises: [StepContent.Exercise] { content?.exercises ?? [] }

    private var isDrilling: Bool {
        switch phase {
        case .exercise, .question: return true
        default: return false
        }
    }

    private var isCentered: Bool {
        switch phase {
        case .intro, .dialog: return false
        default: return true
        }
    }

    @ViewBuilder
    private var header: some View {
        if phase == .loading {
            EmptyView()
        } else if isDrilling {
            drillHeader
        } else {
            fullHeader
        }
    }

    private var drillHeader: some View {
        VStack(spacing: 8) {
            VStack(spacing: 4) {
                Text(stepLabel)
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.mainAccentColor)
                Text(verbatim: step.title)
                    .font(themeStore.semibold(17))
                    .foregroundStyle(themeStore.mainText)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 56)
            .overlay(alignment: .topTrailing) {
                streakMark
            }
            progressBar
                .padding(.top, 2)
        }
        .animation(.easeIn(duration: 0.3), value: streak)
        .overlay(alignment: .topTrailing) {
            if showsReward {
                FloatingRewardLabel(text: "+1", color: themeStore.accentBlue)
                    .id(rewardID)
                    .padding(.trailing, 4)
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder
    private var streakMark: some View {
        if streak >= 3 {
            QuizComboBadge(streak: streak, scale: streakScale)
                .transition(.scale.combined(with: .opacity))
        } else if streak >= 2 {
            HStack(spacing: 4) {
                BurningFlameIcon(size: 14)
                Text("\(streak)")
                    .font(themeStore.bold(14))
                    .foregroundStyle(StreakFireStyle.red)
            }
            .scaleEffect(streakScale)
            .transition(.scale.combined(with: .opacity))
        }
    }

    private var currentExerciseIndex: Int {
        switch phase {
        case .exercise(let index): return index
        case .question: return exercises.count
        default: return 0
        }
    }

    private var progressBar: some View {
        let total = max(exercises.count, 1)
        return Group {
            if themeStore.isDuolingo {
                GeometryReader { geo in
                    let done = CGFloat(min(results.count, total)) / CGFloat(total)
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous).fill(themeStore.dividerColor)
                        Capsule(style: .continuous)
                            .fill(themeStore.accentBlue)
                            .frame(width: max(8, geo.size.width * done))
                    }
                }
                .frame(height: 12)
            } else {
                HStack(spacing: 2) {
                    ForEach(0..<total, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(segmentColor(index))
                            .frame(height: 6)
                    }
                }
                .frame(height: 6)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: results.count)
    }

    private func segmentColor(_ index: Int) -> Color {
        if index < results.count {
            return results[index] ? themeStore.successStrong : themeStore.errorStrong
        }
        if index == currentExerciseIndex, !answered {
            return themeStore.secondaryText.opacity(0.35)
        }
        return themeStore.dividerColor.opacity(0.4)
    }

    private var fullHeader: some View {
        PageTitle(
            title: Text(verbatim: step.title),
            subtitle: !step.goal.isEmpty && phase == .intro ? Text(verbatim: step.goal) : nil,
            eyebrow: Text(stepLabel)
        )
    }

    private var scoreTotal: Int {
        exercises.count + (check == nil ? 0 : 1)
    }

    private var scoreRight: Int {
        correctCount + (check?.ok == true ? 1 : 0)
    }

    private var stepLabel: String {
        if step.id.hasPrefix(LearningPathStore.fixPrefix) {
            return String(localized: "Work on it")
        }
        switch step.kind {
        case .grammar: return String(localized: "Grammar")
        case .phrases: return String(localized: "Phrases")
        case .listening: return String(localized: "Listening")
        case .speaking: return String(localized: "Speaking")
        }
    }

    @ViewBuilder
    private func body(for phase: Phase) -> some View {
        switch phase {
        case .loading:
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                Text("Preparing your step…")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
                    .storyShimmer(active: !reduceMotion)
            }
            .frame(maxWidth: .infinity)
        case .failed:
            Text("Couldn't load this step. Check your connection and try again.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        case .limit:
            Text("You've used today's free AI cards. This drill opens again tomorrow, or right away with PRO.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        case .intro:
            if let content { intro(content) }
        case .dialog:
            if let content { dialog(content) }
        case .exercise(let index):
            if index < exercises.count { exercise(exercises[index]) }
        case .question:
            if let content { question(content) }
        case .done:
            done
        }
    }

    private func intro(_ content: StepContent) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !content.explanation.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                    Text(verbatim: content.explanation)
                        .font(themeStore.regular(16))
                        .foregroundStyle(themeStore.mainText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(DesignSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cleanCard(themeStore: themeStore)
            }
            ForEach(Array(content.examples.enumerated()), id: \.offset) { _, example in
                exampleRow(text: example.text, reading: example.reading, translation: example.translation)
            }
        }
    }

    private func readingText(_ reading: String?) -> some View {
        Group {
            if let reading, !reading.isEmpty {
                Text(verbatim: reading)
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
                    .italic()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func exampleRow(text: String, reading: String? = nil, translation: String, speaker: String? = nil) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let speaker {
                Text(verbatim: speaker)
                    .font(themeStore.bold(13))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(speaker == "A" ? themeStore.mainAccentColor : Color("AccentPink")))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: text)
                    .font(themeStore.medium(17))
                    .foregroundStyle(Color("AccentGold"))
                    .fixedSize(horizontal: false, vertical: true)
                readingText(reading)
                if !translation.isEmpty {
                    Text(verbatim: translation)
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            speakButton(text)
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private func speakButton(_ text: String) -> some View {
        let locked: Bool = {
            _ = ttsUsedToday
            return DailyLimitsManager.isTTSLocked(for: text, isPremium: isPremium)
        }()
        return Button {
            guard !locked else {
                Haptics.warning()
                return
            }
            TTSPlayer.play(
                word: text,
                isPremium: isPremium,
                onNeedsPremium: { Haptics.warning() },
                onPlayingChanged: { playing in
                    if playing {
                        playingText = text
                    } else if playingText == text {
                        playingText = nil
                    }
                }
            )
        } label: {
            SoundWavesView(isPlaying: playingText == text, locked: locked)
                .frame(width: 28, height: 28)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Play pronunciation"))
    }

    private func dialog(_ content: StepContent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Listen first, then peek at the translation.")
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
            ForEach(Array(content.dialog.enumerated()), id: \.offset) { index, line in
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        if shownTranslations.contains(index) {
                            shownTranslations.remove(index)
                        } else {
                            shownTranslations.insert(index)
                        }
                    }
                } label: {
                    exampleRow(
                        text: line.text,
                        reading: line.reading,
                        translation: shownTranslations.contains(index) ? line.translation : "",
                        speaker: line.speaker
                    )
                }
                .buttonStyle(.plain)
            }
            Button {
                playDialog(content.dialog)
            } label: {
                Label("Play the whole dialog", systemImage: "play.fill")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.mainText)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func playDialog(_ lines: [StepContent.Line]) {
        let text = lines.map(\.text).joined(separator: " ")
        TTSPlayer.play(
            word: text,
            isPremium: isPremium,
            onNeedsPremium: { Haptics.warning() },
            onPlayingChanged: { _ in }
        )
    }

    @ViewBuilder
    private func exercise(_ item: StepContent.Exercise) -> some View {
        VStack(spacing: 0) {
            if item.type == .order {
                QuizSentenceBuildingExercise(
                    item: QuizSessionManager.QuizItem(
                        id: UUID(),
                        word: item.answer,
                        translation: item.prompt,
                        transcription: nil,
                        tag: nil,
                        example: nil
                    ),
                    hasAnswered: answered,
                    isCorrect: answeredRight,
                    shakeOffset: shakeOffset,
                    sentenceWords: $pool,
                    selectedSentenceWords: $picked,
                    correctSentenceWords: Self.tokens(item.answer)
                )
                .padding(.horizontal, -DesignSpacing.screenInset)
            } else {
                promptBlock(item)
                    .padding(.bottom, 28)

                switch item.type {
                case .choice:
                    VStack(spacing: 12) {
                        ForEach(options, id: \.self) { option in
                            QuizOptionButton(
                                option: option,
                                isThisCorrect: QuizAnswerMatching.isExactMatch(option, expected: item.answer),
                                isSelected: choice == option,
                                hasAnswered: answered,
                                capitalized: false,
                                onSelect: {
                                    guard !answered else { return }
                                    Haptics.selection()
                                    choice = option
                                    submit(item)
                                }
                            )
                        }
                    }
                    .offset(x: answered && !answeredRight ? shakeOffset : 0)
                case .type:
                    VStack(spacing: 12) {
                        FormTextField(
                            title: String(localized: "Your answer"),
                            text: $typed,
                            status: typedStatus,
                            isDisabled: answered,
                            autocapitalization: .never,
                            disableAutocorrection: true,
                            submitLabel: .go,
                            onSubmit: { submit(item) },
                            externalFocus: $fieldFocused
                        )
                        .offset(x: shakeOffset)
                        if answered, !answeredRight || typedStatus == .almost {
                            correctRow(item.answer)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                case .order:
                    EmptyView()
                }

                feedbackBadge(item)
                    .padding(.top, 16)
            }

            if answered, !item.why.isEmpty {
                Text(verbatim: item.why)
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: answered)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: hintShown)
    }

    private static let blankPattern = /_{2,}|…{1,}/

    private func promptBlock(_ item: StepContent.Exercise) -> some View {
        let hasBlank = item.prompt.firstMatch(of: Self.blankPattern) != nil
        return VStack(spacing: 12) {
            if hasBlank {
                Text("Fill in the blank")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText.opacity(0.7))
            }
            promptText(item, hasBlank: hasBlank)
                .font(themeStore.semibold(22))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .overlay {
                    StarBurst(trigger: answerBurst, radius: 110)
                        .allowsHitTesting(false)
                }
        }
    }

    private func promptText(_ item: StepContent.Exercise, hasBlank: Bool) -> Text {
        guard hasBlank, let match = item.prompt.firstMatch(of: Self.blankPattern) else {
            return Text(verbatim: item.prompt)
        }
        var text = AttributedString(String(item.prompt[..<match.range.lowerBound]))
        var gap: AttributedString
        if answered {
            let tint = themeStore.successStrong
            gap = AttributedString("\u{2009}\(item.answer)\u{2009}")
            gap.foregroundColor = tint.inkTone
            gap.backgroundColor = tint.opacity(0.18)
        } else {
            gap = AttributedString("\u{2009}_____\u{2009}")
            gap.foregroundColor = themeStore.accentBlue
            gap.backgroundColor = themeStore.accentBlue.opacity(0.12)
        }
        gap.font = themeStore.bold(22)
        text += gap
        text += AttributedString(String(item.prompt[match.range.upperBound...]))
        return Text(text)
    }

    @ViewBuilder
    private func feedbackBadge(_ item: StepContent.Exercise) -> some View {
        if answered {
            if answeredRight, typedStatus == .almost {
                QuizFeedbackBadge(icon: "checkmark.circle.fill", text: DuoChaosCopy.almost(), color: themeStore.accentGold)
            } else if answeredRight {
                QuizCorrectFeedbackBadge()
            } else {
                QuizFeedbackBadge(icon: "xmark.circle.fill", text: DuoChaosCopy.wrongReveal(item.answer), color: themeStore.errorStrong)
            }
        } else if hintShown {
            QuizFeedbackBadge(icon: "lightbulb", text: String(localized: "Hint: \(hintText)"), color: themeStore.accentGold)
        }
    }

    private func correctRow(_ answer: String) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: answer)
                .font(themeStore.medium(16))
                .foregroundStyle(themeStore.successStrong.inkTone)
            Spacer(minLength: 0)
            StatusMark(kind: .correct, tint: themeStore.successStrong)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.successSoft)
        )
    }

    private func question(_ content: StepContent) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your turn. Answer in one sentence.")
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: content.question)
                        .font(themeStore.semibold(20))
                        .foregroundStyle(themeStore.mainText)
                        .fixedSize(horizontal: false, vertical: true)
                    readingText(content.questionReading)
                    if !content.questionHint.isEmpty {
                        Text(verbatim: content.questionHint)
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                speakButton(content.question)
            }

            FormTextField(
                title: String(localized: "Your answer"),
                text: $answerText,
                status: check.map { $0.ok ? .correct : .almost } ?? .normal,
                isDisabled: check != nil || checking,
                submitLabel: .send,
                onSubmit: { Task { await checkAnswer(content) } },
                externalFocus: $fieldFocused
            )

            if checking {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Checking…")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                }
            }

            if checkFailed {
                Text("Couldn't check it right now. You can skip this part.")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
            }

            if let check {
                feedback(check)
            }
        }
    }

    private func feedback(_ check: AnswerCheck) -> some View {
        let tint = check.ok ? themeStore.successStrong : Color("AccentGold")
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                StatusMark(kind: check.ok ? .correct : .fixed, tint: tint)
                VStack(alignment: .leading, spacing: 6) {
                    if !check.ok {
                        Text(verbatim: check.corrected)
                            .font(themeStore.medium(17))
                            .foregroundStyle(tint.inkTone)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !check.note.isEmpty {
                        Text(verbatim: check.note)
                            .font(themeStore.regular(15))
                            .foregroundStyle(tint.inkTone.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !check.mistakes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(check.mistakes, id: \.self) { mistake in
                        Text(verbatim: mistake.fix.isEmpty ? mistake.label : "\(mistake.label): \(mistake.fix)")
                            .font(themeStore.regular(14))
                            .foregroundStyle(tint.inkTone.opacity(0.85))
                    }
                    Text("Saved to «Work on it». I'll bring it back.")
                        .font(themeStore.regular(13))
                        .foregroundStyle(themeStore.secondaryText)
                        .padding(.top, 2)
                }
            }
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(tint.opacity(0.12))
        )
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                StickerSymbol(systemName: "checkmark.circle.fill", size: 72)
                StarBurst(trigger: burst)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)

            VStack(spacing: 6) {
                Text("Step done")
                    .font(themeStore.display(28))
                    .foregroundStyle(themeStore.mainText)
                if scoreTotal > 0 {
                    Text("\(scoreRight) of \(scoreTotal) right")
                        .font(themeStore.regular(16))
                        .foregroundStyle(themeStore.secondaryText)
                }
            }
            .frame(maxWidth: .infinity)

            if let words = content?.words, !words.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Words from this step")
                        .font(themeStore.medium(16))
                        .foregroundStyle(themeStore.secondaryText)
                    ForEach(words, id: \.self) { word in
                        wordRow(word)
                    }
                }
            }

            if let next = path.nextStep, !step.id.hasPrefix(LearningPathStore.fixPrefix) || next.id != step.id {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Coming up next")
                        .font(themeStore.medium(13))
                        .foregroundStyle(themeStore.secondaryText)
                    Text(verbatim: next.title)
                        .font(themeStore.semibold(17))
                        .foregroundStyle(themeStore.mainText)
                    if !next.goal.isEmpty {
                        Text(verbatim: next.goal)
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                }
                .padding(DesignSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cleanCard(themeStore: themeStore)
            }
        }
    }

    private func wordRow(_ word: StepContent.NewWord) -> some View {
        let key = word.word.lowercased()
        let saved = addedWords.contains(key) || store.words.contains {
            $0.fromLanguage == languageStore.learningLanguage && $0.word.lowercased() == key
        }
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: word.word)
                    .font(themeStore.semibold(17))
                    .foregroundStyle(themeStore.mainText)
                readingText(word.reading)
                Text(verbatim: word.translation)
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }
            Spacer(minLength: 0)
            if saved {
                Text("Saved")
                    .font(themeStore.medium(14))
                    .foregroundStyle(themeStore.secondaryText)
            } else {
                Button {
                    add(word)
                } label: {
                    AddPlusIcon()
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(themeStore.mainAccentColor))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Add to dictionary"))
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: themeStore.chipRadius, style: .continuous)
                .fill(themeStore.controlFace)
        )
    }

    @ViewBuilder
    private var footer: some View {
        Group {
            switch phase {
            case .loading:
                EmptyView()
            case .limit:
                primary("Close") { onClose() }
            case .failed:
                primary("Try Again") { Task { await load() } }
            case .intro:
                primary("Let's practice") { advance(from: .intro) }
            case .dialog:
                primary("I'm ready") { advance(from: .dialog) }
            case .exercise(let index):
                if index < exercises.count {
                    let item = exercises[index]
                    if !answered, item.type != .choice {
                        let empty = item.type == .type ? typed.trimmingCharacters(in: .whitespaces).isEmpty : picked.isEmpty
                        VStack(spacing: DesignSpacing.buttonGap) {
                            primary("Check", disabled: empty) { submit(item) }
                            Button {
                                giveUp(item)
                            } label: {
                                Text(hintShown ? LocalizedStringKey("Show answer") : LocalizedStringKey("Don't know"))
                                    .duo3DSecondaryStyle()
                            }
                            .buttonStyle(Duo3DButtonStyle())
                        }
                    }
                }
            case .question:
                if check != nil || checkFailed {
                    primary("Continue") { finish() }
                } else {
                    VStack(spacing: DesignSpacing.buttonGap) {
                        primary("Check", disabled: answerText.trimmingCharacters(in: .whitespaces).isEmpty || checking) {
                            if let content { Task { await checkAnswer(content) } }
                        }
                        Button {
                            Haptics.softTap()
                            finish()
                        } label: {
                            Text("Skip")
                                .duo3DSecondaryStyle()
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    }
                }
            case .done:
                primary("Done") { onClose() }
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .padding(.bottom, 8)
        .background(themeStore.appBg.opacity(phase == .loading ? 0 : 1))
    }

    private func primary(_ title: LocalizedStringKey, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.buttonPress()
            action()
        } label: {
            Text(title)
                .duo3DStyle(themeStore.mainAccentColor, isDisabled: disabled)
        }
        .buttonStyle(Duo3DButtonStyle())
        .disabled(disabled)
    }

    private func load() async {
        phase = .loading
        startedAt = Date()
        let isFix = step.id.hasPrefix(LearningPathStore.fixPrefix)
        let needsQuota = isFix && !isPremium && path.cachedContent(for: step) == nil
        if needsQuota, !DailyLimitsManager.canTranslate {
            phase = .limit
            return
        }
        let known = LearningPathStore.knownWords(from: store.words, language: languageStore.learningLanguage)
        do {
            let loaded = try await path.content(
                for: step,
                learningLanguage: languageStore.learningLanguage,
                nativeLanguage: languageStore.nativeLanguage,
                level: languageStore.learningLevel,
                knownWords: known
            )
            if needsQuota {
                DailyLimitsManager.recordTranslation()
            }
            content = loaded
            Analytics.track("path_step_open", ["kind": step.kind.rawValue])
            withAnimation(.easeOut(duration: 0.25)) { phase = .intro }
        } catch {
            phase = .failed
        }
    }

    private func advance(from current: Phase) {
        guard let content else { return }
        resetExercise()
        let next: Phase
        switch current {
        case .intro:
            next = !content.dialog.isEmpty ? .dialog : (content.exercises.isEmpty ? .question : .exercise(0))
        case .dialog:
            next = content.exercises.isEmpty ? .question : .exercise(0)
        case .exercise(let index):
            if index + 1 < content.exercises.count {
                next = .exercise(index + 1)
            } else {
                next = content.question.isEmpty ? .done : .question
            }
        default:
            next = .done
        }
        if next == .done {
            finish()
            return
        }
        if case .exercise(let index) = next {
            prepare(content.exercises[index])
        }
        withAnimation(.easeOut(duration: 0.22)) { phase = next }
    }

    private func resetExercise() {
        choice = nil
        typed = ""
        typedStatus = .normal
        pool = []
        picked = []
        answered = false
        answeredRight = false
        hintShown = false
        hintText = ""
        shakeOffset = 0
    }

    private func prepare(_ item: StepContent.Exercise) {
        switch item.type {
        case .order:
            var chips = Self.tokens(item.answer).map { SentenceChip(text: $0) }
            if chips.count > 1 {
                let original = chips.map(\.text)
                for _ in 0..<5 where chips.map(\.text) == original {
                    chips.shuffle()
                }
            }
            pool = chips
        case .type:
            fieldFocused = true
        case .choice:
            var seen = Set<String>()
            let unique = item.options.filter { seen.insert($0).inserted }
            options = UITestSeed.isActive ? unique : unique.shuffled()
        }
    }

    private func submit(_ item: StepContent.Exercise) {
        guard !answered else { return }
        let right: Bool
        switch item.type {
        case .choice:
            guard let choice else { return }
            right = QuizAnswerMatching.isExactMatch(choice, expected: item.answer)
        case .type:
            let value = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return }
            if QuizAnswerMatching.isExactMatch(value, expected: item.answer) {
                typedStatus = .correct
                right = true
            } else if QuizAnswerMatching.normalize(item.answer).count > 4,
                      QuizAnswerMatching.isAlmostMatch(value, expected: item.answer) {
                typedStatus = .almost
                right = true
            } else if !hintShown {
                showHint(for: item)
                return
            } else {
                typedStatus = .wrong
                right = false
            }
        case .order:
            guard !picked.isEmpty else { return }
            right = QuizAnswerMatching.isExactMatch(
                picked.map(\.text).joined(separator: " "),
                expected: item.answer
            )
        }
        record(right, item: item)
    }

    private func showHint(for item: StepContent.Exercise) {
        Haptics.quizWrong()
        shake()
        let primary = QuizAnswerMatching.normalize(item.answer)
        let first = primary.first.map { String($0).uppercased() } ?? "?"
        hintText = String(localized: "\(first)..., \(primary.count) letters")
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { hintShown = true }
        typed = ""
        fieldFocused = true
    }

    private func giveUp(_ item: StepContent.Exercise) {
        guard !answered else { return }
        Haptics.softTap()
        switch item.type {
        case .type:
            if typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                typedStatus = .normal
            } else {
                typedStatus = .wrong
            }
        case .order:
            picked = SentenceChip.chips(from: Self.tokens(item.answer))
            pool = []
        case .choice:
            break
        }
        record(false, item: item)
    }

    private func record(_ right: Bool, item: StepContent.Exercise) {
        answeredRight = right
        results.append(right)
        if right {
            correctCount += 1
            streak += 1
            celebrate()
        } else {
            streak = 0
            Haptics.quizWrong()
            shake()
            logExerciseMistake(item)
        }
        fieldFocused = false
        if right {
            panelTitle = typedStatus == .almost ? DuoChaosCopy.almost() : (correctFeedback ?? DuoChaosCopy.correct())
        } else {
            panelTitle = DuoChaosCopy.wrongReveal(item.answer)
        }
        withAnimation(.easeOut(duration: 0.2)) { answered = true }
    }

    private func celebrate() {
        rewardID += 1
        let current = rewardID
        showsReward = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            if rewardID == current { showsReward = false }
        }
        if typedStatus == .almost {
            Haptics.quizAlmost()
            correctFeedback = nil
        } else if streak == 3 || streak == 5 {
            Haptics.quizCorrect(streak: streak)
            Haptics.combo(streak: streak)
            correctFeedback = DuoChaosCopy.streak(streak)
        } else {
            Haptics.quizCorrect(streak: streak)
            correctFeedback = DuoChaosCopy.correct()
        }
        if streak >= 2 {
            streakScale = 1.4
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { streakScale = 1 }
        }
        if !reduceMotion {
            answerBurst += 1
        }
    }

    private func shake() {
        guard !reduceMotion else { return }
        Task { @MainActor in
            for step: CGFloat in [12, -10, 6, -3, 0] {
                withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = step }
                try? await Task.sleep(for: .milliseconds(70))
            }
        }
    }

    private func logExerciseMistake(_ item: StepContent.Exercise) {
        let given: String
        switch item.type {
        case .choice: given = choice ?? ""
        case .type: given = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        case .order: given = picked.map(\.text).joined(separator: " ")
        }
        guard !given.isEmpty else { return }
        path.log([AnswerCheck.Mistake(label: step.title, fix: "\(given) → \(item.answer)")])
    }

    private func checkAnswer(_ content: StepContent) async {
        let value = answerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !checking, check == nil else { return }
        checking = true
        checkFailed = false
        defer { checking = false }
        do {
            let result = try await ClaudeLearn.checkAnswer(
                question: content.question,
                answer: value,
                learningLanguage: languageStore.learningLanguage,
                nativeLanguage: languageStore.nativeLanguage,
                level: languageStore.learningLevel,
                topics: path.topicTitles
            )
            path.log(result.mistakes)
            if result.ok {
                Haptics.quizCorrect(streak: 1)
            } else {
                Haptics.quizAlmost()
            }
            withAnimation(.easeOut(duration: 0.2)) { check = result }
        } catch {
            checkFailed = true
        }
    }

    private func finish() {
        path.markDone(step, startedAt: startedAt)
        StudyActivityStore.shared.recordStudy()
        Analytics.track("path_step_done", ["kind": step.kind.rawValue])
        Haptics.success()
        withAnimation(.easeOut(duration: 0.25)) { phase = .done }
        if !reduceMotion {
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                burst += 1
            }
        }
    }

    static func tokens(_ sentence: String) -> [String] {
        let spaced = sentence.split(separator: " ").map(String.init)
        guard spaced.count <= 1 else { return spaced }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = sentence
        var pieces: [String] = []
        var cursor = sentence.startIndex
        tokenizer.enumerateTokens(in: sentence.startIndex..<sentence.endIndex) { range, _ in
            let end = range.upperBound
            pieces.append(String(sentence[cursor..<end]))
            cursor = end
            return true
        }
        if cursor < sentence.endIndex, !pieces.isEmpty {
            pieces[pieces.count - 1] += sentence[cursor...]
        }
        return pieces.isEmpty ? [sentence] : pieces
    }

    private func add(_ word: StepContent.NewWord) {
        let stored = StoredWord(
            word: word.word,
            type: "",
            translation: word.translation,
            example: nil,
            fromLanguage: languageStore.learningLanguage,
            toLanguage: languageStore.nativeLanguage,
            needsEnrichment: true
        )
        store.add(stored)
        addedWords.insert(word.word.lowercased())
        Haptics.quizMatch()
        NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
    }
}

#Preview {
    let step = PathStep(id: "articles", kind: .grammar, title: "Артикли le, la, les", goal: "Поймёшь, какой артикль ставить перед словом")
    let path = LearningPathStore.shared
    path.use(language: "Français")
    path.seed(StepContent(
        explanation: "Во французском у каждого слова есть род. Перед мужским словом ставим le, перед женским la, а во множественном числе всегда les.",
        examples: [
            .init(text: "le café", translation: "кофе"),
            .init(text: "la plage", translation: "пляж"),
            .init(text: "les amis", translation: "друзья")
        ],
        dialog: [],
        exercises: [
            .init(type: .choice, prompt: "___ plage est belle.", options: ["Le", "La", "Les"], answer: "La", why: "Plage — женского рода, поэтому la.")
        ],
        words: [.init(word: "la plage", translation: "пляж")],
        question: "Qu'est-ce que tu aimes ?",
        questionHint: "Что ты любишь? Используй le, la или les."
    ), for: step)
    return NavigationStack {
        PathStepView(step: step) {}
    }
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
    .environmentObject(WordsStore())
}
