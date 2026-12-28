import SwiftUI
import UIKit

struct StoryView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @Environment(\.dismiss) private var dismiss

    @State private var story: StoryResult?
    @State private var isLoading = false
    @State private var loadingLine = DuoChaosCopy.storyWriting()
    @State private var errorMessage: String?
    @State private var errorCanRetry = true
    @State private var showTranslation = false
    @State private var showPremiumWall = false
    @State private var limitKind: DailyLimitKind?
    @AppStorage(DailyLimitsManager.ttsKey) private var ttsUsedToday: Int = 0
    @State private var storySeeds: [StorySeed] = []
    @State private var selectedSeedID: UUID?
    @State private var quizAnswers: [UUID: Bool] = [:]
    @State private var showReview = false
    @State private var speakingID: UUID?
    @State private var actionError: String?
    @State private var errorIsOffline = false
    @State private var writingWords: [String] = []
    @State private var revealStep = 3
    @State private var revealBurst = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    loadingView
                } else if let story {
                    VStack(spacing: 0) {
                        ScrollViewReader { proxy in
                            ScrollView(showsIndicators: false) {
                                storyContent(story)
                                    .padding(.horizontal, DesignSpacing.screenInset)
                                    .padding(.top, 24)
                                    .padding(.bottom, 12)
                                    .frame(maxWidth: 600, alignment: .leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .onChange(of: selectedSeedID) { _, id in
                                guard id != nil else { return }
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    proxy.scrollTo("gloss", anchor: .bottom)
                                }
                            }
                        }
                        storyActions
                            .opacity(revealStep >= 3 ? 1 : 0)
                            .offset(y: revealStep >= 3 ? 0 : 30)
                    }
                } else if let errorMessage {
                    errorView(errorMessage)
                        .padding(.horizontal, DesignSpacing.screenInset)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(themeStore.appBg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear { Analytics.track("story_open") }
        .task {
            guard story == nil else { return }
            if let saved = StoryArchive.today() {
                apply(saved.result, seeds: saved.seeds, answers: saved.answers)
            } else {
                await load()
            }
        }
        .fullScreenCover(isPresented: $showPremiumWall) {
            PremiumView(asWall: true)
                .environmentObject(themeStore)
        }
        .dailyLimitCover($limitKind, onClose: {
            guard story == nil else { return }
            if isPremium {
                Task { await load() }
            } else {
                dismiss()
            }
        })
        .fullScreenCover(isPresented: $showReview) {
            if let story {
                StoryReviewSession(
                    seeds: reviewSeeds(in: story),
                    answers: quizAnswers,
                    choices: { choices(for: $0) },
                    onAnswer: { seed, remembered in
                        answerQuiz(seed, remembered: remembered)
                    },
                    onFinished: {
                        showReview = false
                        Task { await load() }
                    }
                )
                .environmentObject(themeStore)
            }
        }
    }

    private func storyContent(_ story: StoryResult) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Self.plainText(story.title, words: story.usedWords))
                .font(themeStore.display(24))
                .tracking(-0.4)
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .background(alignment: .center) {
                    StarBurst(trigger: revealBurst, radius: 80, starSize: 16, ringColor: themeStore.mainAccentColor)
                        .frame(width: 60, height: 60)
                }
                .padding(.top, DesignSpacing.titleTop)
                .padding(.bottom, DesignSpacing.titleBottom)
                .opacity(revealStep >= 1 ? 1 : 0)
                .offset(y: revealStep >= 1 ? 0 : -24)
                .scaleEffect(revealStep >= 1 ? 1 : 0.92, anchor: .center)

            Text(highlightedStory(story.story, words: story.usedWords))
                .font(themeStore.regular(19))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.leading)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.openURL, OpenURLAction { url in
                    guard url.scheme == "droword-word",
                          let host = url.host,
                          let id = UUID(uuidString: host) else { return .discarded }
                    toggleSeed(id)
                    return .handled
                })
                .opacity(revealStep >= 2 ? 1 : 0)
                .blur(radius: revealStep >= 2 ? 0 : 10)
                .offset(y: revealStep >= 2 ? 0 : 18)

            if showTranslation {
                Text(Self.plainText(story.translation, words: story.usedWords))
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Group {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showTranslation.toggle() }
                Haptics.lightImpact()
            } label: {
                Text(showTranslation ? "Hide translation" : "Show translation")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !story.usedWords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Slipped into the story")
                        .font(themeStore.medium(15))
                        .foregroundStyle(themeStore.mainText)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    FlowLayout(spacing: 8) {
                        ForEach(Array(usedSeeds(in: story).enumerated()), id: \.element.id) { index, seed in
                            Button {
                                toggleSeed(seed.id)
                            } label: {
                                Text(seed.word)
                                    .font(themeStore.medium(14))
                                    .foregroundStyle(Color("AccentGold"))
                                    .padding(.vertical, 6)
                                    .padding(.horizontal, 12)
                                    .background(
                                        Capsule().fill(Color("AccentGold").opacity(selectedSeedID == seed.id ? 0.28 : 0.14))
                                    )
                            }
                            .buttonStyle(.plain)
                            .scaleEffect(revealStep >= 3 ? 1 : 0.4)
                            .rotationEffect(.degrees(revealStep >= 3 ? 0 : (index.isMultiple(of: 2) ? -12 : 10)))
                            .opacity(revealStep >= 3 ? 1 : 0)
                            .animation(
                                .spring(response: 0.45, dampingFraction: 0.58).delay(Double(index) * 0.12),
                                value: revealStep
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 4)
            }

            }
            .opacity(revealStep >= 3 ? 1 : 0)

            if let seed = storySeeds.first(where: { $0.id == selectedSeedID }) {
                wordGloss(seed)
                    .id("gloss")
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var storyActions: some View {
        VStack(spacing: DesignSpacing.buttonGap) {
            if let actionError {
                Text(actionError)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.errorStrong)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            Button {
                Haptics.buttonPress()
                beginNewStory()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                    Text("New story")
                }
                .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())

            if !isPremium {
                Text("\(DailyLimitsManager.storiesRemaining) free stories left today")
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .frame(maxWidth: 600, alignment: .leading)
        .padding(.horizontal, DesignSpacing.screenInset)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func beginNewStory() {
        if let story, reviewSeeds(in: story).contains(where: { quizAnswers[$0.id] == nil }) {
            showReview = true
            return
        }
        Task { await load() }
    }

    private func toggleSeed(_ id: UUID) {
        Haptics.selection()
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedSeedID = selectedSeedID == id ? nil : id
        }
    }

    private func wordGloss(_ seed: StorySeed) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(seed.word)
                    .font(themeStore.medium(16))
                    .foregroundStyle(themeStore.mainText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(seed.translation)
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                if voiceLocked(seed.word) {
                    Haptics.softTap()
                    limitKind = .voice
                    return
                }
                TTSPlayer.play(
                    word: seed.word,
                    isPremium: isPremium,
                    onNeedsPremium: { limitKind = .voice },
                    onUsedLastFree: { limitKind = .voice },
                    onPlayingChanged: { speakingID = $0 ? seed.id : nil }
                )
            } label: {
                SoundWavesView(isPlaying: speakingID == seed.id, locked: voiceLocked(seed.word))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Play pronunciation"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cleanCard(themeStore: themeStore, cornerRadius: themeStore.cardRadius)
    }

    private func answerQuiz(_ seed: StorySeed, remembered: Bool) {
        guard quizAnswers[seed.id] == nil else { return }
        quizAnswers[seed.id] = remembered
        store.bringStoryReviewCloser(id: seed.id, remembered: remembered)
        saveProgress()
    }

    private func reviewSeeds(in story: StoryResult) -> [StorySeed] {
        usedSeeds(in: story).filter { !choices(for: $0).isEmpty }
    }

    private func choices(for seed: StorySeed) -> [String] {
        var seen = Set<String>()
        var distractors: [String] = []
        for translation in store.words.compactMap(\.translation).shuffled() {
            let key = Self.folded(translation)
            guard !translation.isEmpty, key != Self.folded(seed.translation), !seen.contains(key) else { continue }
            seen.insert(key)
            distractors.append(translation)
            if distractors.count == 2 { break }
        }
        guard !distractors.isEmpty else { return [] }
        return ([seed.translation] + distractors).shuffled()
    }

    private func usedSeeds(in story: StoryResult) -> [StorySeed] {
        storySeeds.filter { seed in
            story.usedWords.contains { Self.folded($0) == Self.folded(seed.word) }
        }
    }
    private var loadingView: some View {
        StoryWritingView(words: writingWords, line: loadingLine)
        .onAppear {
            loadingLine = DuoChaosCopy.storyWriting()
        }
        .task(id: isLoading) {
            guard isLoading else { return }
            while !Task.isCancelled && isLoading {
                try? await Task.sleep(for: .seconds(2.4))
                guard isLoading else { break }
                withAnimation(.easeInOut(duration: 0.25)) {
                    loadingLine = DuoChaosCopy.storyWriting()
                }
            }
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            StickerSymbol(
                systemName: !errorCanRetry ? "book.pages" : (errorIsOffline ? "wifi.slash" : "exclamationmark.triangle"),
                size: 88
            )
            .padding(.bottom, 4)
            Text(message)
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
            if errorCanRetry {
                Button {
                    Task { await load() }
                } label: {
                    Text(DuoChaosCopy.storyTryAgain())
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func highlightedStory(_ text: String, words: [String]) -> AttributedString {
        let cleaned = Self.plainText(text, words: words)
        let base = themeStore.uiFont(size: 19, weight: .regular)
        let bold = themeStore.uiFont(size: 19, weight: .bold)
        let highlights: [(word: String, forms: [String], link: URL?)] = usedSeeds(in: StoryResult(
            title: "",
            story: cleaned,
            translation: "",
            usedWords: words
        )).map { seed in
            (seed.word, seed.forms, URL(string: "droword-word://\(seed.id.uuidString)"))
        }
        return HighlightedExample.makeStory(
            text: cleaned,
            highlights: highlights,
            baseColor: UIColor(themeStore.mainText),
            highlightColor: UIColor(Color("AccentGold")),
            baseFont: base,
            highlightFont: bold
        )
    }

    private static func plainText(_ text: String, words: [String]) -> String {
        var result = text
        let wrappers: [(String, String)] = [
            ("***", "***"),
            ("**", "**"),
            ("*", "*"),
            ("__", "__"),
            ("_", "_"),
            ("\"", "\""),
            ("«", "»"),
            ("“", "”"),
            ("‘", "’"),
            ("'", "'"),
            ("`", "`")
        ]
        for word in words where word.count >= 2 {
            for (left, right) in wrappers {
                result = result.replacingOccurrences(
                    of: "\(left)\(word)\(right)",
                    with: word,
                    options: [.caseInsensitive, .diacriticInsensitive]
                )
            }
        }
        result = result.replacingOccurrences(of: #"\*\*\*(.+?)\*\*\*"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\*\*(.+?)\*\*"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\*(.+?)\*"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"(?<=\S)\*+"#, with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\*+(?=\S)"#, with: "", options: .regularExpression)
        for word in words where word.count >= 2 {
            for mark in ["\"", "«", "»", "“", "”", "`"] {
                result = result.replacingOccurrences(
                    of: "\(mark)\(word)",
                    with: word,
                    options: [.caseInsensitive, .diacriticInsensitive]
                )
                result = result.replacingOccurrences(
                    of: "\(word)\(mark)",
                    with: word,
                    options: [.caseInsensitive, .diacriticInsensitive]
                )
            }
        }
        return result
    }

    private func voiceLocked(_ word: String) -> Bool {
        _ = ttsUsedToday
        return DailyLimitsManager.isTTSLocked(for: word, isPremium: isPremium)
    }

    private func load() async {
        let seeds = StoryWordPicker.candidates(
            from: store.words,
            learningLanguage: languageStore.learningLanguage,
            preferredTags: LearningProfileStore.shared.preferredTagNames
        )
        guard seeds.count >= 3 else {
            errorCanRetry = false
            errorMessage = String(localized: "Add a few more words first to make a story.")
            return
        }
        guard isPremium || DailyLimitsManager.canGenerateStory else {
            limitKind = .stories
            return
        }
        errorMessage = nil
        actionError = nil
        errorCanRetry = true
        showTranslation = false
        showReview = false
        writingWords = seeds.map(\.word).shuffled()
        withAnimation { isLoading = true }
        do {
            let profile = LearningProfileStore.shared
            let result = try await generateStory(
                words: seeds.map(\.word),
                languageStore: languageStore,
                goal: profile.goal.localizedTitle,
                topics: profile.topics.map(\.localizedTitle)
            )
            if !isPremium {
                DailyLimitsManager.recordStory()
            }
            StoryArchive.save(SavedReading(day: DateFormatting.todayString, result: result, seeds: seeds))
            if reduceMotion {
                apply(result, seeds: seeds)
                Haptics.success()
            } else {
                revealStep = 0
                apply(result, seeds: seeds)
                Task { await playReveal() }
            }
        } catch {
            withAnimation { isLoading = false }
            errorCanRetry = true
            let isOffline = !NetworkMonitor.shared.isConnected
                || (error as? APIError).map { if case .noConnection = $0 { return true }; return false } ?? false
            let message = isOffline
                ? String(localized: "You're offline. Connect to generate a story.")
                : String(localized: "Couldn't create a story right now. Please try again.")
            errorIsOffline = isOffline
            if story == nil {
                errorMessage = message
            } else {
                withAnimation { actionError = message }
            }
        }
    }

    private func playReveal() async {
        try? await Task.sleep(for: .milliseconds(120))
        Haptics.storyReady()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) {
            revealStep = 1
        }
        try? await Task.sleep(for: .milliseconds(340))
        revealBurst += 1
        withAnimation(.easeOut(duration: 0.6)) {
            revealStep = 2
        }
        try? await Task.sleep(for: .milliseconds(520))
        revealStep = 3
        guard let story else { return }
        for _ in usedSeeds(in: story) {
            try? await Task.sleep(for: .milliseconds(120))
            Haptics.sparkleTick()
        }
    }

    private func apply(_ result: StoryResult, seeds: [StorySeed], answers: [StoryQuizAnswer] = []) {
        storySeeds = seeds
        selectedSeedID = nil
        speakingID = nil
        quizAnswers = Dictionary(uniqueKeysWithValues: answers.map { ($0.id, $0.remembered) })
        story = result
        isLoading = false
    }

    private func saveProgress() {
        guard let story else { return }
        let answers = quizAnswers.map { StoryQuizAnswer(id: $0.key, remembered: $0.value) }
        StoryArchive.save(SavedReading(
            day: DateFormatting.todayString,
            result: story,
            seeds: storySeeds,
            answers: answers
        ))
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

private struct StoryReviewSession: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var themeStore: ThemeStore

    let seeds: [StorySeed]
    let answers: [UUID: Bool]
    let choices: (StorySeed) -> [String]
    let onAnswer: (StorySeed, Bool) -> Void
    let onFinished: () -> Void

    @State private var index = 0
    @State private var localAnswers: [UUID: Bool] = [:]
    @State private var options: [String] = []
    @State private var selected: String?
    @State private var hasAnswered = false
    @State private var isCorrect = false
    @State private var showingResults = false
    @State private var panelTitle = ""
    @State private var streak = 0
    @State private var streakScale: CGFloat = 1
    @State private var shakeOffset: CGFloat = 0
    @State private var rewardID = 0
    @State private var showsReward = false

    var body: some View {
        NavigationStack {
            Group {
                if showingResults {
                    results
                } else if let seed = currentSeed {
                    question(seed)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(themeStore.appBg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear(perform: start)
    }

    private var currentSeed: StorySeed? {
        seeds.indices.contains(index) ? seeds[index] : nil
    }

    private func question(_ seed: StorySeed) -> some View {
        VStack(spacing: 0) {
            progressHeader

            QuizMultipleChoiceExercise(
                item: QuizSessionManager.QuizItem(
                    id: seed.id,
                    word: seed.word,
                    translation: seed.translation,
                    transcription: nil,
                    tag: nil,
                    example: nil
                ),
                hasAnswered: hasAnswered,
                isCorrect: isCorrect,
                isReversed: false,
                options: options,
                selectedOption: selected,
                shakeOffset: shakeOffset,
                onSelect: { choose($0, seed: seed) }
            )

            if hasAnswered {
                QuizAnswerPanel(
                    outcome: isCorrect ? .correct : .wrong,
                    title: panelTitle,
                    onContinue: { advance() }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .environment(\.quizFeedbackInPanel, true)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: hasAnswered)
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(min(index + 1, seeds.count))/\(seeds.count)")
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.secondaryText)
                Spacer()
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
            .padding(.horizontal, 24)

            QuizSegmentedBar(
                total: seeds.count,
                answered: index,
                results: seeds.prefix(index).map { localAnswers[$0.id] ?? false },
                hasAnswered: hasAnswered,
                isCorrect: isCorrect
            )
        }
        .padding(.top, 8)
        .animation(.easeIn(duration: 0.32), value: streak)
        .overlay(alignment: .topTrailing) {
            if showsReward {
                FloatingRewardLabel(text: "+1", color: themeStore.accentBlue)
                    .id(rewardID)
                    .padding(.trailing, 28)
                    .allowsHitTesting(false)
            }
        }
    }

    private func celebrate() {
        streak += 1
        rewardID += 1
        let current = rewardID
        showsReward = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            if rewardID == current { showsReward = false }
        }
        if streak >= 2 {
            streakScale = 1.4
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { streakScale = 1 }
        }
    }

    private func shake() {
        let steps: [CGFloat] = [12, -10, 6, -3, 0]
        Task { @MainActor in
            for step in steps {
                withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = step }
                try? await Task.sleep(for: .milliseconds(70))
            }
        }
    }

    private var results: some View {
        let remembered = seeds.filter { localAnswers[$0.id] == true }
        let missed = seeds.filter { localAnswers[$0.id] == false }
        return VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    if !remembered.isEmpty {
                        resultRows(remembered, tint: themeStore.successStrong)
                    }
                    if !missed.isEmpty {
                        resultRows(missed, tint: themeStore.errorStrong)
                    }
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 24)
                .padding(.bottom, 12)
            }
            Button {
                Haptics.buttonPress()
                onFinished()
                dismiss()
            } label: {
                Text("Done")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.horizontal, DesignSpacing.screenInset)
            .padding(.bottom, 12)
        }
    }

    private func resultRows(_ seeds: [StorySeed], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(seeds) { seed in
                HStack(spacing: 8) {
                    Text(seed.word)
                        .font(themeStore.medium(15))
                        .foregroundStyle(tint.inkTone)
                    Text(seed.translation)
                        .font(themeStore.regular(15))
                        .foregroundStyle(tint.inkTone.opacity(0.75))
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.chipRadius, style: .continuous)
                        .fill(tint.opacity(0.1))
                )
            }
        }
    }

    private func start() {
        localAnswers = answers
        if let first = seeds.firstIndex(where: { answers[$0.id] == nil }) {
            index = first
            prepare(first)
            showingResults = false
        } else {
            showingResults = true
        }
    }

    private func prepare(_ next: Int) {
        guard seeds.indices.contains(next) else {
            showingResults = true
            return
        }
        let made = choices(seeds[next])
        if made.isEmpty {
            advance(from: next)
            return
        }
        index = next
        options = made
        selected = nil
        hasAnswered = false
        isCorrect = false
    }

    private func choose(_ choice: String, seed: StorySeed) {
        guard !hasAnswered, localAnswers[seed.id] == nil else { return }
        let remembered = Self.folded(choice) == Self.folded(seed.translation)
        selected = choice
        isCorrect = remembered
        panelTitle = remembered ? DuoChaosCopy.correct() : DuoChaosCopy.wrongReveal(seed.translation)
        hasAnswered = true
        localAnswers[seed.id] = remembered
        if remembered {
            celebrate()
            Haptics.quizCorrect(streak: streak)
        } else {
            streak = 0
            Haptics.quizWrong()
            shake()
        }
        onAnswer(seed, remembered)
    }

    private func advance() {
        advance(from: index)
    }

    private func advance(from current: Int) {
        if let next = seeds.indices.first(where: { $0 > current && localAnswers[seeds[$0].id] == nil }) {
            prepare(next)
        } else {
            showingResults = true
        }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

#Preview("Story") {
    StoryView()
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
}
