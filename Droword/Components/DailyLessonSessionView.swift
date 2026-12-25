import SwiftUI

struct DailyLessonSessionView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @ObservedObject private var path = LearningPathStore.shared
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @Environment(\.dismiss) private var dismiss

    let plan: DailyLessonPlan
    @State private var quizComplete = false
    @State private var trickyDone = false
    @State private var activeStep: PathStep?

    private var offeredStep: PathStep? {
        guard !path.stepDoneToday() || isPremium else { return nil }
        return path.nextStep
    }

    private var trickyWords: [StoredWord] {
        Array(plan.words.filter(WordMastery.isLeech).prefix(2))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !quizComplete {
                    Text(plan.title)
                        .sheetTitle()
                }

                if let activeStep {
                    PathStepView(step: activeStep) { dismiss() }
                        .transition(.opacity)
                } else if plan.canStart, !trickyDone, !trickyWords.isEmpty {
                    TrickyWordsIntro(words: trickyWords) {
                        withAnimation(.easeInOut(duration: 0.25)) { trickyDone = true }
                    }
                    .transition(.opacity)
                } else if plan.canStart {
                    QuizMixedView(
                        sessionSize: plan.words.count,
                        persistSession: false,
                        presetWords: plan.words,
                        recordsLesson: true,
                        onCompleteChange: { quizComplete = $0 },
                        nextStep: offeredStep,
                        onNextStep: {
                            guard let step = offeredStep else { return }
                            Analytics.track("path_step_from_lesson")
                            withAnimation(.easeInOut(duration: 0.25)) { activeStep = step }
                        }
                    )
                } else {
                    PracticeEmptyContent(
                        illustration: AnyView(EmptyPracticeArt()),
                        icon: "rectangle.stack.badge.plus",
                        title: String(localized: "Need a few more words"),
                        subtitle: String(localized: "Add at least 4 words and this lesson unlocks."),
                        tip: String(localized: "Tag them with your topics so the next lesson hits harder."),
                        ctaTitle: "Add a word",
                        onCTA: {
                            NotificationCenter.default.post(name: .openAddWord, object: nil)
                        }
                    )
                }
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
        .task {
            let known = LearningPathStore.knownWords(from: store.words, language: languageStore.learningLanguage)
            await path.ensurePath(
                learningLanguage: languageStore.learningLanguage,
                nativeLanguage: languageStore.nativeLanguage,
                level: languageStore.learningLevel,
                knownWords: known
            )
            if known.count >= 3, NetworkMonitor.shared.isConnected,
               let step = offeredStep, path.cachedContent(for: step) == nil {
                _ = try? await path.content(
                    for: step,
                    learningLanguage: languageStore.learningLanguage,
                    nativeLanguage: languageStore.nativeLanguage,
                    level: languageStore.learningLevel,
                    knownWords: known
                )
            }
        }
        .onAppear {
            let pendingIDs = plan.words.filter { !$0.introduced }.map(\.id)
            if !pendingIDs.isEmpty {
                store.markIntroduced(ids: pendingIDs)
            }
        }
    }
}

private struct TrickyWordsIntro: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let words: [StoredWord]
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Tricky ones first")
                            .font(themeStore.bold(22))
                            .foregroundStyle(themeStore.mainText)
                        Text("These slipped a few times. Here's a hook to keep them.")
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    ForEach(words) { word in
                        card(for: word)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
            }

            Button {
                Haptics.buttonPress()
                onDone()
            } label: {
                Text("Got it, let's go")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func card(for word: StoredWord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(word.word.displayCapitalized)
                .font(themeStore.semibold(22))
                .foregroundStyle(themeStore.mainText)
            if let translation = word.translation, !translation.isEmpty {
                Text(translation)
                    .font(themeStore.medium(17))
                    .foregroundStyle(themeStore.mainText)
            }
            if let hook = hook(for: word) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                        .padding(.top, 2)
                    Text(hook)
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let example = word.example, !example.isEmpty {
                Text(example)
                    .font(themeStore.regular(15))
                    .foregroundStyle(Color("AccentGold"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private func hook(for word: StoredWord) -> String? {
        for candidate in [word.mnemonic, word.explanation, word.breakdown] {
            if let text = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                return text
            }
        }
        return nil
    }
}

#Preview {
    DailyLessonSessionView(plan: DailyLessonPlan(
        title: "Today's lesson",
        subtitle: "A short set for today",
        words: [],
        minutes: 4,
        styleLabel: "Mixed",
        topicLabels: ["Travel"],
        canStart: true,
        isDone: false,
        correct: 0,
        total: 0,
        tomorrowWords: [],
        nextReviewCount: 0,
        nextReviewDate: nil
    ))
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
        .environmentObject(BadgeStore())
}
