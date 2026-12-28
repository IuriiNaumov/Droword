import SwiftUI

struct LearningPathView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore
    @ObservedObject private var path = LearningPathStore.shared
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @Environment(\.dismiss) private var dismiss

    @State private var openStep: PathStep?
    @State private var showLevelCheck = false
    @State private var showAlphabet = false
    @State private var celebration: MilestoneType?

    private var known: [String] {
        LearningPathStore.knownWords(from: store.words, language: languageStore.learningLanguage)
    }

    private var wordCount: Int {
        store.words.filter { $0.fromLanguage == languageStore.learningLanguage }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if AlphabetChart.hasChart(for: languageStore.learningLanguage) {
                        alphabetRow
                    }
                    if path.hasPath {
                        nextCard
                        weakSection
                        roadSection
                    } else if path.isLoadingPath {
                        VStack(spacing: 16) {
                            ProgressView()
                                .controlSize(.large)
                            Text("Planning your path…")
                                .font(themeStore.medium(15))
                                .foregroundStyle(themeStore.secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        failedCard
                    }
                    levelCard
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .solidTopEdge(themeStore.appBg)
            .background(themeStore.appBg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CloseButton()
                }
            }
        }
        .task {
            await loadPath()
            celebrateIfFinished()
        }
        .onChange(of: openStep) { _, step in
            if step == nil { celebrateIfFinished() }
        }
        .onChange(of: languageStore.learningLevel) { _, _ in
            Task { await loadPath() }
        }
        .fullScreenCover(item: $celebration) { milestone in
            MilestoneCelebrationView(milestone: milestone) {
                celebration = nil
            }
            .environmentObject(themeStore)
        }
        .fullScreenCover(item: $openStep) { step in
            NavigationStack {
                PathStepView(step: step) { openStep = nil }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            CloseButton { openStep = nil }
                        }
                    }
            }
            .environmentObject(themeStore)
            .environmentObject(languageStore)
            .environmentObject(store)
        }
        .sheet(isPresented: $showAlphabet) {
            AlphabetView(language: languageStore.learningLanguage)
                .environmentObject(themeStore)
        }
        .fullScreenCover(isPresented: $showLevelCheck) {
            LevelCheckView()
                .environmentObject(themeStore)
                .environmentObject(languageStore)
                .environmentObject(store)
        }
    }

    private func loadPath() async {
        await path.ensurePath(
            learningLanguage: languageStore.learningLanguage,
            nativeLanguage: languageStore.nativeLanguage,
            level: languageStore.learningLevel,
            knownWords: known
        )
    }

    private var alphabetRow: some View {
        Button {
            Haptics.buttonPress()
            showAlphabet = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "character.book.closed")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(themeStore.mainText)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Alphabet")
                        .font(themeStore.semibold(17))
                        .foregroundStyle(themeStore.mainText)
                    Text("Every letter and how it sounds")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(themeStore.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(DesignSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cleanCard(themeStore: themeStore)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("path.alphabet")
    }

    private var header: some View {
        VStack(spacing: 6) {
            PageTitle(
                title: Text("Your path"),
                subtitle: Text(verbatim: "\(languageStore.learningLanguage) · \(languageStore.learningLevel)")
            )
            if path.hasPath {
                QuizSegmentedBar.steps(path.stepsDone, current: path.nextStepIndex)
                    .padding(.top, 6)
                Text("\(path.doneCount) of \(path.state.steps.count) steps")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var nextCard: some View {
        if let next = path.nextStep {
            let canStart = path.canStartNewStep(isPremium: isPremium)
            VStack(alignment: .leading, spacing: 12) {
                Text("Next step")
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.mainAccentColor)
                Text(verbatim: next.title)
                    .font(themeStore.bold(22))
                    .foregroundStyle(themeStore.mainText)
                    .fixedSize(horizontal: false, vertical: true)
                if !next.goal.isEmpty {
                    Text(verbatim: next.goal)
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if canStart {
                    Button {
                        Haptics.buttonPress()
                        openStep = next
                    } label: {
                        Text(path.stepDoneToday() ? "One more step" : "Start · 2 min")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .padding(.top, 4)
                } else {
                    Text("Today's step is done. The next one opens tomorrow.")
                        .font(themeStore.medium(15))
                        .foregroundStyle(themeStore.mainText)
                        .padding(.top, 4)
                }
            }
            .padding(DesignSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cleanCard(themeStore: themeStore)
        } else if path.isFinished {
            finishCard
        }
    }

    private var finishCard: some View {
        let level = path.state.level.isEmpty ? languageStore.learningLevel : path.state.level
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StickerSymbol(systemName: "medal", size: 44)
                Text("Level \(level): path done")
                    .font(themeStore.bold(22))
                    .foregroundStyle(themeStore.mainText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(path.hasFreeCheck
                 ? "All \(path.state.steps.count) steps are behind you. Check your level: if you've grown, the next path starts at the new one."
                 : "Ready for more? I'll plan new steps you haven't seen yet.")
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if path.hasFreeCheck {
                Button {
                    Haptics.buttonPress()
                    showLevelCheck = true
                } label: {
                    Text("Check my level")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
                .accessibilityIdentifier("path.finish.check")
            }
            Button {
                Haptics.buttonPress()
                path.startNextPath()
                Task { await loadPath() }
            } label: {
                if path.hasFreeCheck {
                    Text("12 more steps at \(level)")
                        .duo3DSecondaryStyle()
                } else {
                    Text("12 more steps at \(level)")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
            }
            .buttonStyle(Duo3DButtonStyle())
            .accessibilityIdentifier("path.finish.more")
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private func celebrateIfFinished() {
        guard path.needsFinishCelebration, openStep == nil, celebration == nil else { return }
        let level = path.state.level.isEmpty ? languageStore.learningLevel : path.state.level
        path.markFinishCelebrated()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            celebration = .badge(
                id: "path.\(level).\(path.pathsDone)",
                emoji: "🏆",
                title: String(localized: "Level \(level): path done!"),
                message: String(localized: "\(path.state.steps.count) steps in a row. That's real progress, not luck.")
            )
        }
    }

    private var weakSection: some View {
        let topics = Array(path.weakTopics().prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            Text("Work on it")
                .font(themeStore.semibold(20))
                .foregroundStyle(themeStore.mainText)
            if topics.isEmpty {
                Text("Mistakes from your answers land here, and I'll turn them into short drills.")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(topics) { topic in
                    Button {
                        Haptics.buttonPress()
                        openStep = path.fixStep(for: topic)
                    } label: {
                        WeakTopicRow(label: topic.label, fix: topic.fixes.first, count: topic.count)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var roadSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ahead of you")
                .font(themeStore.semibold(20))
                .foregroundStyle(themeStore.mainText)
            VStack(spacing: 0) {
                ForEach(Array(path.state.steps.enumerated()), id: \.element.id) { index, step in
                    roadRow(step, number: index + 1)
                }
            }
            if path.doneCount >= max(path.state.steps.count - 2, 1) {
                Text("When these are done, I'll plan the next stretch from what you already know.")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func roadRow(_ step: PathStep, number: Int) -> some View {
        let done = path.isDone(step)
        let current = path.nextStep?.id == step.id
        return PathRoadRow(number: number, title: step.title, kind: step.kind, done: done, current: current)
        .contentShape(Rectangle())
        .onTapGesture {
            guard done else { return }
            openStep = step
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? Text("Done") : (current ? Text("Next") : Text(verbatim: "")))
    }


    private var failedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Couldn't plan your path. Check your connection and try again.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
            Button {
                Task { await loadPath() }
            } label: {
                Text("Try Again")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
        }
    }

    private var levelCard: some View {
        let last = path.state.checks.last
        let due = path.levelCheckDue(wordCount: wordCount)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Level check")
                .font(themeStore.semibold(20))
                .foregroundStyle(themeStore.mainText)
            if let last {
                Text("Last check: \(last.level), \(last.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLanguage.locale)))")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                if path.state.checks.count > 1 {
                    Text(verbatim: path.state.checks.suffix(6).map(\.level).joined(separator: " → "))
                        .font(themeStore.medium(15))
                        .foregroundStyle(themeStore.mainText)
                }
            } else {
                Text("12 quick questions from A1 to C2. Once a month is enough to see how you grow.")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !due, !isPremium, let last {
                Text("Next free check: \(last.date.addingTimeInterval(LearningPathStore.levelCheckInterval).formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLanguage.locale)))")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            } else if wordCount < LearningPathStore.levelCheckMinWords, !isPremium, !path.hasFreeCheck {
                Text("Opens at \(LearningPathStore.levelCheckMinWords) words in your dictionary.")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            } else {
            Button {
                Haptics.buttonPress()
                showLevelCheck = true
            } label: {
                if due {
                    Text("Check my level")
                        .duo3DStyle(themeStore.mainAccentColor)
                } else {
                    Text("Check my level")
                        .duo3DSecondaryStyle()
                }
            }
            .buttonStyle(Duo3DButtonStyle())
            }
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }
}

struct PathRoadRow: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let number: Int
    let title: String
    let kind: PathStep.Kind
    let done: Bool
    let current: Bool

    static func kindLabel(_ kind: PathStep.Kind) -> String {
        switch kind {
        case .grammar: return String(localized: "Grammar")
        case .phrases: return String(localized: "Phrases")
        case .listening: return String(localized: "Listening")
        case .speaking: return String(localized: "Speaking")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(done ? themeStore.mainAccentColor : (current ? themeStore.mainAccentColor.opacity(0.15) : themeStore.controlFace))
                    .frame(width: 30, height: 30)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Text(verbatim: "\(number)")
                        .font(themeStore.semibold(13))
                        .foregroundStyle(current ? themeStore.mainAccentColor : themeStore.secondaryText)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .font(current ? themeStore.semibold(16) : themeStore.regular(16))
                    .foregroundStyle(themeStore.mainText)
                Text(Self.kindLabel(kind))
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .opacity(done || current ? 1 : 0.55)
    }
}

struct WeakTopicRow: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let label: String
    let fix: String?
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: label)
                    .font(themeStore.semibold(17))
                    .foregroundStyle(themeStore.mainText)
                if let fix {
                    Text(verbatim: fix)
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            Text("\(count) mistakes")
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.errorStrong.inkTone)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(themeStore.errorStrong.opacity(0.12)))
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(themeStore.mainText)
                .accessibilityHidden(true)
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }
}
