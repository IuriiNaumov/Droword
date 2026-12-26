import SwiftUI
import UIKit
import ObjectiveC
import Combine
import AVFoundation
import StoreKit

struct HomeView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @EnvironmentObject private var suggested: SuggestedWordsStore
    @EnvironmentObject private var studyTimeTracker: StudyTimeTracker
    @StateObject private var challengeManager = DailyChallengeManager.shared
    @ObservedObject private var learningProfile = LearningProfileStore.shared
    @ObservedObject private var studyActivity = StudyActivityStore.shared
    @ObservedObject private var network = NetworkMonitor.shared
    @ObservedObject private var learningPath = LearningPathStore.shared

    @State private var showAddWordView = false
    @State private var sharedWord: String = ""
    @State private var showScanFromShare = false
    @State private var coachAfterScan = false
    @State private var sharedExtractText: String = ""
    @State private var sharedScanImage: UIImage?
    @State private var selectedTab: Tab = .home
    @StateObject private var tabBarVisibility = TabBarVisibility()
    @State private var activeMilestone: MilestoneType?
    @AppStorage(AppStorageKeys.lastCelebratedWordCount) private var lastCelebratedWordCount: Int = 0
    @AppStorage(AppStorageKeys.lastCelebratedDailyGoal) private var lastCelebratedDailyGoalDate: String = ""
    @AppStorage(AppStorageKeys.hasSeenSuggestedIntro) private var hasSeenSuggestedIntro: Bool = false
    @AppStorage(AppStorageKeys.seasonalEffectsEnabled) private var seasonalEffectsEnabled: Bool = false
    @AppStorage(AppStorageKeys.seasonalAnimationEnabled) private var seasonalAnimationEnabled: Bool = true
    @AppStorage(AppStorageKeys.hasSeenCoachMarks) private var hasSeenCoachMarks: Bool = false
    @AppStorage(AppStorageKeys.hasSeenFirstWords) private var hasSeenFirstWords: Bool = false
    @AppStorage(AppStorageKeys.hasSeenStudyExtrasPrompt) private var hasSeenStudyExtrasPrompt: Bool = false
    @AppStorage(AppStorageKeys.hasSeenReminderInvite) private var hasSeenReminderInvite: Bool = false
    @AppStorage(AppStorageKeys.notifGlobalEnabled) private var notificationsEnabled: Bool = false
    @AppStorage(AppStorageKeys.lastProPromptDate) private var lastProPromptDate: String = ""
    @AppStorage(AppStorageKeys.hasRequestedReview) private var hasRequestedReview: Bool = false
    @Environment(\.requestReview) private var requestReview
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.hasEverAddedWord) private var hasEverAddedWord: Bool = false
    @AppStorage(AppStorageKeys.hasSeenPerfectQuizPaywall) private var hasSeenPerfectQuizPaywall: Bool = false
    @AppStorage(AppStorageKeys.showWordPacks) private var showWordPacksSection: Bool = true
    @AppStorage(AppStorageKeys.showDailyChallenges) private var showDailyChallengesSection: Bool = false
    @AppStorage(AppStorageKeys.showHomeReading) private var showHomeReading: Bool = true
    @AppStorage(AppStorageKeys.homeQuietedV1) private var homeQuietedV1: Bool = false
    @AppStorage(AppStorageKeys.dailyLessonDoneDismissedDay) private var dailyLessonDoneDismissedDay: String = ""
    @AppStorage(AppStorageKeys.dailyLessonCelebratedDay) private var dailyLessonCelebratedDay: String = ""
    @AppStorage(AppStorageKeys.weeklyRecapSeenWeek) private var weeklyRecapSeenWeek: String = ""

    @State private var softCoverQueue: [HomeSoftCover] = []
    @State private var presentedSoftCover: HomeSoftCover?
    @State private var showChallenges = false
    @State private var showWordPacks = false
    @State private var showPremiumFromLimit = false
    @State private var enrichmentToast: String?
    @State private var copiedToast = false
    @State private var copiedToastToken = 0
    @State private var cachedRecentWords: [StoredWord] = []
    @State private var showDailyLesson = false
    @State private var quickLesson = false
    @State private var showUseWords = false
    @State private var sharedCard: SharedWordPayload?
    @State private var sharedList: SharedWordListPayload?
    @State private var showAudioLesson = false
    @State private var showLearningPath = false
    @State private var showStory = false
    @State private var showStreakCalendar = false
    @State private var recentCardAppeared: Set<UUID> = []
    @State private var lastSuggestionTodayCount: Int?
    @State private var reviewPromptShownThisSession = false
    @State private var proInviteShownThisSession = false

    enum Tab: String, CaseIterable, Identifiable {
        case home
        case practice
        case add
        case list

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .home: return "Home"
            case .list: return "Dictionary"
            case .practice: return "Practice"
            case .add: return "Add"
            }
        }

        var systemImage: String {
            switch self {
            case .home: return "house"
            case .list: return "rectangle.portrait.on.rectangle.portrait"
            case .practice: return "bolt"
            case .add: return "plus.circle"
            }
        }
    }

    private let coachMarkSteps: [CoachMarkStep] = CoachMarkCatalog.homeSteps

    private var todayDayString: String {
        DateFormatting.dayFormatter.string(from: Date())
    }

    private var lessonReadyToStart: Bool {
        let plan = DailyLessonBuilder.plan(
            words: store.words,
            profile: learningProfile,
            learningLanguage: languageStore.learningLanguage
        )
        return plan.canStart && !plan.isDone
    }

    private var lessonNeedsWords: Bool {
        !lessonReadyToStart && !StudyActivityStore.shared.isLessonDone()
    }

    private func openPendingLearningPath() {
        guard SplashGate.pendingLearningPath else { return }
        guard !showDailyLesson, !showAddWordView else { return }
        SplashGate.pendingLearningPath = false
        selectedTab = .home
        showLearningPath = true
    }

    private var pathLine: String {
        if learningPath.isFinished {
            return learningPath.hasFreeCheck
                ? String(localized: "Path done! Check your level")
                : String(localized: "Path done! 12 more steps are ready")
        }
        guard let next = learningPath.nextStep else {
            return String(localized: "Your path: grammar, phrases, listening")
        }
        return String(localized: "Step \(learningPath.stepNumber) of \(learningPath.state.steps.count): \(next.title)")
    }

    private var beyondWordsItems: [BeyondWordsSection.Item] {
        var items: [BeyondWordsSection.Item] = []
        if LearningPathStore.showsOnHome(hasPath: learningPath.hasPath, online: network.isConnected) {
            items.append(.init(id: "path", icon: "map", title: String(localized: "Your path"), subtitle: pathLine) {
                Analytics.track("path_open")
                showLearningPath = true
            })
        }
        if showHomeReading,
           network.isConnected,
           StoryWordPicker.candidates(
               from: store.words,
               learningLanguage: languageStore.learningLanguage,
               preferredTags: []
           ).count >= 3 {
            items.append(.init(id: "reading", icon: "book.pages", title: String(localized: "Reading"), subtitle: DuoChaosCopy.readingSubtitle()) {
                showStory = true
            })
        }
        if showWordPacksSection {
            let packsReady = WordPacksHome.availableCount(
                learning: languageStore.learningLanguage,
                native: languageStore.nativeLanguage,
                words: store.words,
                online: network.isConnected
            )
            if packsReady > 0 {
                items.append(.init(id: "packs", icon: "rectangle.stack", title: String(localized: "Word Packs"), subtitle: RussianPlural.packsReady(packsReady)) {
                    showWordPacks = true
                })
            }
        }
        return items
    }

    private var homeIsInFront: Bool {
        selectedTab == .home
            && !showDailyLesson
            && !showUseWords
            && sharedCard == nil
            && sharedList == nil
            && !showAudioLesson
            && !showLearningPath
            && !showAddWordView
            && !showStory
            && !showStreakCalendar
            && presentedSoftCover == nil
            && activeMilestone == nil
    }

    private var lessonCelebrationPending: Bool {
        studyActivity.isLessonDone()
            && dailyLessonCelebratedDay != todayDayString
            && dailyLessonDoneDismissedDay != todayDayString
    }

    var body: some View {
        homeOverlays(homeEvents(homeCovers(tabRoot)))
    }

    @ViewBuilder
    private var tabRoot: some View {
        let _ = pinMenuBarWhenEmpty()
        TabView(selection: $selectedTab) {
            mainContent
                .background(TabBarSlideInstaller(hidden: tabBarVisibility.hidden))
                .tabItem { tabLabel(for: .home) }
                .tag(Tab.home)

            DictionaryView()
                .tabItem { tabLabel(for: .list) }
                .tag(Tab.list)

            PracticeView(onCloseResults: { selectedTab = .home })
                .tabItem { tabLabel(for: .practice) }
                .tag(Tab.practice)

            Color.clear
                .tabItem { tabLabel(for: .add) }
                .tag(Tab.add)
        }
        .tint(themeStore.mainAccentColor)
        .background(themeStore.appBg.ignoresSafeArea())
        .drowordTabBarMinimizeNever()
        .environmentObject(suggested)
        .environmentObject(tabBarVisibility)
        .onAppear {
            tabBarVisibility.allowsHide = !store.words.isEmpty
            if store.words.isEmpty { tabBarVisibility.show() }
        }
        .onChange(of: store.words.isEmpty) { _, isEmpty in
            tabBarVisibility.allowsHide = !isEmpty
            if isEmpty { tabBarVisibility.show() }
        }
        .onChange(of: selectedTab) { _, newValue in
            tabBarVisibility.show()
            NotificationCenter.default.post(name: .dismissReactionPicker, object: nil)
            if newValue != .list {
                NotificationCenter.default.post(name: .exitDictionarySelect, object: nil)
            }
            if newValue == .add {
                Haptics.addWordTap()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                    showAddWordView = true
                }
                selectedTab = .home
            }
        }
    }

    private func pinMenuBarWhenEmpty() {
        tabBarVisibility.allowsHide = !store.words.isEmpty
    }

    private func tabLabel(for tab: Tab) -> some View {
        Image(uiImage: MenuBarIcons.image(for: tab, selected: selectedTab == tab))
            .accessibilityLabel(Text(tab.title))
    }

    private func homeCovers<Content: View>(_ content: Content) -> some View {
        content
        .fullScreenCover(isPresented: $showAddWordView, onDismiss: {
            sharedWord = ""
            if hasSeenFirstWords, !hasSeenCoachMarks, !store.words.isEmpty {
                enqueueSoftCover(.coachMarks)
            }
            checkSuggestionTrigger()
            considerStudyExtrasPrompt()
            considerReviewPrompt()
            considerReminderInvite()
            presentNextSoftCoverIfNeeded()
        }) {
            AddWordView(initialWord: sharedWord, store: store)
                .environmentObject(store)
                .environmentObject(themeStore)
                .environmentObject(languageStore)
                .tint(themeStore.mainAccentColor)
                .transaction { $0.disablesAnimations = true }
        }
        .fullScreenCover(isPresented: $showScanFromShare, onDismiss: {
            sharedExtractText = ""
            sharedScanImage = nil
            SharedScanInbox.clear()
            if coachAfterScan {
                coachAfterScan = false
                if !hasSeenCoachMarks, !store.words.isEmpty {
                    enqueueSoftCover(.coachMarks)
                }
            }
            considerStudyExtrasPrompt()
            considerReviewPrompt()
            presentNextSoftCoverIfNeeded()
        }) {
            ScanWordsView(store: store, initialText: sharedExtractText, initialImage: sharedScanImage)
                .environmentObject(themeStore)
                .environmentObject(languageStore)
                .environmentObject(store)
                .tint(themeStore.mainAccentColor)
                .transaction { $0.disablesAnimations = true }
        }
        .fullScreenCover(isPresented: $showChallenges) {
            DailyChallengeDetailView(manager: challengeManager)
                .environmentObject(themeStore)
                .environmentObject(store)
                .environmentObject(languageStore)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showWordPacks, onDismiss: {
            considerStudyExtrasPrompt()
            considerReviewPrompt()
            presentNextSoftCoverIfNeeded()
        }) {
            WordPacksDetailView()
                .environmentObject(themeStore)
                .environmentObject(languageStore)
                .environmentObject(store)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showPremiumFromLimit, onDismiss: {
            presentNextSoftCoverIfNeeded()
        }) {
            PremiumView(asWall: true)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showDailyLesson, onDismiss: {
            quickLesson = false
            refreshCachedWordData()
            considerReminderInvite()
            considerReminderTime()
            presentNextSoftCoverIfNeeded()
        }) {
            let fullPlan = DailyLessonBuilder.plan(
                words: store.words,
                profile: learningProfile,
                learningLanguage: languageStore.learningLanguage
            )
            DailyLessonSessionView(plan: quickLesson ? fullPlan.quick() : fullPlan)
            .environmentObject(store)
            .environmentObject(languageStore)
            .environmentObject(themeStore)
            .environmentObject(badgeStore)
            .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showUseWords, onDismiss: {
            presentNextSoftCoverIfNeeded()
        }) {
            UseWordsSessionView(words: todaysLessonWords)
                .environmentObject(store)
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
        .task(id: languageStore.learningLanguage + languageStore.learningLevel) {
            learningPath.use(language: languageStore.learningLanguage)
            let known = LearningPathStore.knownWords(from: store.words, language: languageStore.learningLanguage)
            guard network.isConnected else { return }
            await learningPath.ensurePath(
                learningLanguage: languageStore.learningLanguage,
                nativeLanguage: languageStore.nativeLanguage,
                level: languageStore.learningLevel,
                knownWords: known
            )
            if let step = learningPath.nextStep, learningPath.cachedContent(for: step) == nil {
                _ = try? await learningPath.content(
                    for: step,
                    learningLanguage: languageStore.learningLanguage,
                    nativeLanguage: languageStore.nativeLanguage,
                    level: languageStore.learningLevel,
                    knownWords: known
                )
            }
        }
        .fullScreenCover(isPresented: $showLearningPath, onDismiss: {
            presentNextSoftCoverIfNeeded()
        }) {
            LearningPathView()
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .environmentObject(store)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showAudioLesson, onDismiss: {
            presentNextSoftCoverIfNeeded()
        }) {
            AudioLessonView(words: DailyLessonBuilder.plan(
                words: store.words,
                profile: learningProfile,
                learningLanguage: languageStore.learningLanguage
            ).words)
            .environmentObject(languageStore)
            .environmentObject(themeStore)
            .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(item: $sharedCard, onDismiss: {
            refreshCachedWordData()
            presentNextSoftCoverIfNeeded()
        }) { payload in
            SharedWordPage(payload: payload)
                .environmentObject(store)
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(item: $sharedList, onDismiss: {
            refreshCachedWordData()
            presentNextSoftCoverIfNeeded()
        }) { list in
            SharedWordListPage(list: list)
                .environmentObject(store)
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showStory) {
            StoryView()
                .environmentObject(store)
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
        .fullScreenCover(isPresented: $showStreakCalendar) {
            ProgressScreen()
            .environmentObject(store)
            .environmentObject(languageStore)
            .environmentObject(themeStore)
            .environmentObject(studyTimeTracker)
            .tint(themeStore.mainAccentColor)
        }
    }

    private func homeEvents<Content: View>(_ content: Content) -> some View {
        content
        .onReceive(NotificationCenter.default.publisher(for: .sharedWordReceived)) { notification in
            SplashGate.pendingAddWord = nil
            if let word = notification.userInfo?["word"] as? String {
                sharedWord = word
                selectedTab = .home
                showAddWordView = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sharedCardReceived)) { _ in
            openPendingSharedCard()
        }
        .onReceive(NotificationCenter.default.publisher(for: .sharedTextReceived)) { notification in
            let text = (notification.userInfo?["text"] as? String) ?? ""
            sharedExtractText = text
            sharedScanImage = nil
            selectedTab = .home
            showScanFromShare = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .sharedImageReceived)) { _ in
            openScanPage()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDictionarySearch)) { _ in
            selectedTab = .list
        }
        .onReceive(NotificationCenter.default.publisher(for: .openLearningPath)) { _ in
            openPendingLearningPath()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openScan)) { _ in
            SplashGate.pendingScan = false
            openScanPage()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openFromWidget)) { notification in
            let host = notification.userInfo?["host"] as? String ?? "open"
            if host == "scan" {
                openScanPage()
                return
            }
            if host == "practice" {
                selectedTab = .practice
                return
            }
            if host == "dictionary" || host == "list" {
                selectedTab = .list
                return
            }
            selectedTab = .home
            if host == "add" || lessonNeedsWords {
                showAddWordView = true
            } else if lessonReadyToStart {
                showDailyLesson = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAddWord)) { _ in
            selectedTab = .home
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                showAddWordView = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .copiedToClipboard)) { _ in
            Haptics.tick()
            copiedToastToken += 1
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                copiedToast = true
            }
            Task { @MainActor in
                let token = copiedToastToken
                try? await Task.sleep(for: .seconds(1.8))
                guard token == copiedToastToken else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    copiedToast = false
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .wordsEnriched)) { notification in
            guard let words = notification.userInfo?["words"] as? [String], !words.isEmpty else { return }
            let message = words.count == 1
                ? String(localized: "\"\(words[0])\" updated with translation")
                : String(localized: "\(words.count) words updated with translations")
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                enrichmentToast = message
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3.5))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    enrichmentToast = nil
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .perfectQuizCompleted)) { _ in
            guard !isPremium && !hasSeenPerfectQuizPaywall else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                hasSeenPerfectQuizPaywall = true
                enqueueSoftCover(.motivationalPaywall)
            }
        }
        .onChange(of: suggested.suggestedWords.count) { _, newCount in
            guard newCount > 0, !hasSeenSuggestedIntro else { return }
            hasSeenSuggestedIntro = true
            enqueueSoftCover(.suggestedIntro)
        }
        .onChange(of: store.words.count) { oldValue, newValue in
            guard newValue > oldValue else { return }

            let added = newValue - oldValue
            challengeManager.recordWordsAdded(count: added)
            checkSuggestionTrigger()

            let todayStr = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
            if lastCelebratedDailyGoalDate != todayStr {
                if let goal = challengeManager.dailyGoalChallenge, goal.isCompleted {
                    lastCelebratedDailyGoalDate = todayStr
                    activeMilestone = .dailyGoal
                    badgeStore.recordDailyGoalCompletion()
                    NotificationManager.shared.scheduleDailyGoalCompletion()
                }
            }

            let wordMilestones = [10, 25, 50, 100, 200, 500]
            for m in wordMilestones {
                if newValue >= m, lastCelebratedWordCount < m {
                    lastCelebratedWordCount = m
                    badgeStore.markCelebrated(ids: ["words.\(m)"])
                    activeMilestone = .wordCount(m)
                    break
                }
            }

            presentPendingBadgeCelebrationIfNeeded()
            considerStudyExtrasPrompt()
            considerReviewPrompt()
        }
    }

    private func homeOverlays<Content: View>(_ content: Content) -> some View {
        content
        .fullScreenCover(item: $activeMilestone) { milestone in
            MilestoneCelebrationView(
                milestone: milestone,
                wordsCount: store.words.count,
                daysSinceStart: daysSinceStart
            ) {
                activeMilestone = nil
                presentNextSoftCoverIfNeeded()
            }
            .environmentObject(themeStore)
        }
        .fullScreenCover(item: $presentedSoftCover) { cover in
            softCoverContent(cover)
        }
        .overlay(alignment: .top) {
            if let toast = enrichmentToast {
                BannerToastView(type: .success, message: toast)
                    .zIndex(200)
            }

            if copiedToast, selectedTab == .list {
                BannerToastView(
                    type: .dark,
                    message: String(localized: "Copied"),
                    icon: "doc.on.doc",
                    duration: 1.5,
                    fromEdge: .top,
                    compact: true
                )
                .id(copiedToastToken)
                .padding(.top, 8)
                .zIndex(201)
            }
        }
        .overlay(alignment: .bottom) {
            if copiedToast, selectedTab != .list {
                BannerToastView(
                    type: .success,
                    message: String(localized: "Copied"),
                    duration: 1.5,
                    fromEdge: .bottom,
                    compact: true
                )
                .id(copiedToastToken)
                .padding(.bottom, 58)
                .zIndex(201)
            }
        }
    }

    private var mainContent: some View {
        ScrollViewReader { _ in
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                ProfileHeaderView(onOpenProgress: {
                    Analytics.track("progress_open")
                    showStreakCalendar = true
                })
                    .padding(.bottom, 16)

                TimelineView(.periodic(from: .now, by: 15)) { context in
                    let plan = DailyLessonBuilder.plan(
                        words: store.words,
                        profile: learningProfile,
                        learningLanguage: languageStore.learningLanguage,
                        now: context.date
                    )
                    let dismissedDone = plan.isDone && dailyLessonDoneDismissedDay == todayDayString
                    if !dismissedDone, !store.words.isEmpty {
                        DailyLessonCard(
                            plan: plan,
                            onStart: {
                                quickLesson = false
                                showDailyLesson = true
                            },
                            onQuickStart: {
                                Analytics.track("lesson_quick_start")
                                quickLesson = true
                                showDailyLesson = true
                            },
                            onListen: {
                                Analytics.track("audio_lesson_open")
                                showAudioLesson = true
                            },
                            onUseWords: todaysLessonWords.isEmpty ? nil : {
                                showUseWords = true
                            },
                            onAddWords: {
                                Haptics.buttonPress()
                                showAddWordView = true
                            },
                            onDismissDone: {
                                dailyLessonDoneDismissedDay = todayDayString
                            },
                            celebrate: homeIsInFront && lessonCelebrationPending,
                            onCelebrated: {
                                dailyLessonCelebratedDay = todayDayString
                            }
                        )
                        .padding(.horizontal, 20)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }


                let beyondItems = beyondWordsItems
                if !beyondItems.isEmpty {
                    BeyondWordsSection(items: beyondItems)
                        .padding(.horizontal, 20)
                }

                if showDailyChallengesSection, challengeManager.showsOnHome {
                    DailyChallengeButton(manager: challengeManager) {
                        showChallenges = true
                    }
                    .accessibilityLabel(Text("Daily Challenges"))
                    .accessibilityHint(Text("\(challengeManager.completedCount) of \(challengeManager.challenges.count) completed"))
                    .padding(.horizontal, 20)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if network.isConnected,
                   suggested.hasContent(for: languageStore.learningLanguage) {
                    SuggestedWordsView()
                        .environmentObject(suggested)
                        .padding(.horizontal, 20)
                }

                if !network.isConnected {
                    StatusBannerView(
                        icon: "wifi.slash",
                        iconColor: themeStore.mainText,
                        title: "You're offline",
                        subtitle: "Dictionary works. AI features wait for a connection.",
                        useCard: true
                    )
                    .padding(.horizontal, 20)
                }

                if !cachedRecentWords.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recently added")
                            .zoomerTitle(22)
                            .environmentObject(themeStore)
                            .padding(.horizontal, 36)

                        if !isPremium && !DailyLimitsManager.canTranslate {
                            enrichmentLimitBanner
                                .padding(.horizontal, 20)
                        }

                        ForEach(Array(cachedRecentWords.enumerated()), id: \.element.id) { index, word in
                            WordCardView(
                                word: word.word,
                                translation: word.translation,
                                type: word.type,
                                example: word.example,
                                transcription: word.transcription,
                                comment: word.comment,
                                explanation: word.explanation,
                                breakdown: word.breakdown,
                                tag: word.tag,
                                collocations: word.collocations,
                                synonyms: word.synonyms,
                                antonyms: word.antonyms,
                                mnemonic: word.mnemonic,
                                reaction: word.reaction,
                                storedWord: word
                            ) {
                                store.remove(word)
                            } onReaction: { emoji in
                                store.setReaction(for: word.id, reaction: emoji)
                            }
                            .padding(.horizontal, 20)
                            .opacity(recentCardAppeared.contains(word.id) ? 1 : 0)
                            .offset(y: recentCardAppeared.contains(word.id) ? 0 : 20)
                            .onAppear {
                                let delay = Double(index) * 0.08
                                _ = withAnimation(.spring(response: 0.4, dampingFraction: 0.8).delay(delay)) {
                                    recentCardAppeared.insert(word.id)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                } else {
                    let empty = DuoChaosCopy.homeEmpty(hasWords: hasEverAddedWord)
                    Text("Recently added")
                        .zoomerTitle(22)
                        .environmentObject(themeStore)
                        .padding(.horizontal, 36)
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    PracticeEmptyContent(
                        icon: "text.badge.plus",
                        title: hasEverAddedWord
                            ? String(localized: "No recent words")
                            : String(localized: "Your word garden is waiting"),
                        subtitle: empty.subtitle,
                        ctaTitle: LocalizedStringKey(empty.cta),
                        onCTA: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                showAddWordView = true
                            }
                        },
                        ctaFeedback: { Haptics.addWordTap() }
                    )
                    .padding(.top, 12)
                    .frame(minHeight: 320)
                }
            }
            .padding(.bottom, 20)
            .iPadContentWidth()
        }
        .background {
            ZStack {
                themeStore.appBg
                if seasonalEffectsEnabled {
                    SeasonalOverlayView(animated: seasonalAnimationEnabled)
                        .allowsHitTesting(false)
                }
            }
            .ignoresSafeArea()
        }
        .onAppear {
            if let pending = SplashGate.pendingAddWord {
                SplashGate.pendingAddWord = nil
                sharedWord = pending
                selectedTab = .home
                showAddWordView = true
            }
            if SplashGate.pendingDictionarySearch != nil {
                selectedTab = .list
            }
            openPendingLearningPath()
            openPendingSharedCard()
            if SplashGate.pendingScan {
                SplashGate.pendingScan = false
                openScanPage()
            } else {
                openSharedScanImage()
            }
            if !homeQuietedV1 {
                showDailyChallengesSection = false
                homeQuietedV1 = true
            }
            refreshCachedWordData()
            challengeManager.refreshIfNeeded()

            if !showAddWordView && !hasSeenFirstWords && store.words.isEmpty {
                enqueueSoftCover(.firstWords)
            } else if !hasSeenCoachMarks && hasSeenFirstWords && !store.words.isEmpty {
                enqueueSoftCover(.coachMarks)
            }

            presentPendingBadgeCelebrationIfNeeded()
            considerWeeklyRecap()
            considerReviewPrompt()
            considerProInvite()
        }
        .onChange(of: store.revision) { _, _ in refreshCachedWordData() }
        .onChange(of: languageStore.learningLanguage) { _, _ in refreshCachedWordData() }
        .onChange(of: badgeStore.quizCompletions) { _, _ in presentPendingBadgeCelebrationIfNeeded() }
        .onChange(of: badgeStore.suggestedWordsAccepted) { _, _ in presentPendingBadgeCelebrationIfNeeded() }
        .onChange(of: badgeStore.dailyGoalCompletions) { _, _ in presentPendingBadgeCelebrationIfNeeded() }
        .onChange(of: activeMilestone) { _, newValue in
            if newValue == nil {
                presentPendingBadgeCelebrationIfNeeded()
                considerStudyExtrasPrompt()
                considerReviewPrompt()
                considerProInvite()
            }
        }
        }
    }

    private func presentPendingBadgeCelebrationIfNeeded() {
        guard activeMilestone == nil, presentedSoftCover == nil, !hardCoverBlocking else { return }
        badgeStore.checkForNewUnlocks(totalWords: store.totalWordsAdded)
        guard let badge = badgeStore.pendingCelebration else { return }
        badgeStore.dismissPendingCelebration()
        activeMilestone = .badge(
            id: badge.id,
            emoji: badge.emoji,
            title: String(localized: "Badge unlocked!"),
            message: "\(badge.title) — \(badge.description)"
        )
    }

    private var enrichmentLimitBanner: some View {
        StatusBannerView(
            icon: "clock",
            iconColor: themeStore.mainText,
            title: "Daily limit reached",
            subtitle: "New words won't get translations until tomorrow. Upgrade to Pro for unlimited."
        )
        .padding(16)
        .cleanCard(themeStore: themeStore, cornerRadius: themeStore.cardRadius)
        .onTapGesture {
            Haptics.softTap()
            showPremiumFromLimit = true
        }
        .accessibilityLabel(Text("Daily limit reached"))
        .accessibilityHint(Text("Tap to upgrade to Pro"))
    }

    private var daysSinceStart: Int {
        let str = UserDefaults.standard.string(forKey: AppStorageKeys.firstUseDate) ?? ""
        guard let start = DateFormatting.dayFormatter.date(from: str) else { return 1 }
        return max(1, Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 1)
    }

    private func openSharedScanImage() {
        guard SharedScanInbox.hasPending else { return }
        openScanPage()
    }

    private func openScanPage() {
        if let image = SharedScanInbox.peekImage() {
            sharedScanImage = image
        } else {
            sharedScanImage = nil
        }
        sharedExtractText = ""
        selectedTab = .home
        showAddWordView = false
        if showScanFromShare {
            showScanFromShare = false
            DispatchQueue.main.async {
                showScanFromShare = true
            }
        } else {
            showScanFromShare = true
        }
    }

    private func refreshCachedWordData() {
        let language = languageStore.learningLanguage
        cachedRecentWords = Array(store.words
            .filter { $0.fromLanguage == language }
            .sorted(by: { $0.dateAdded > $1.dateAdded })
            .prefix(3))
    }

    private var todaysLessonWords: [StoredWord] {
        let ids = StudyActivityStore.shared.todaysLessonWordIDs()
        let byID = Dictionary(store.words.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Array(ids.compactMap { byID[$0] }
            .filter { !($0.translation ?? "").isEmpty }
            .prefix(3))
    }

    private func considerReminderInvite() {
        guard !hasSeenReminderInvite, !notificationsEnabled else { return }
        guard StudyActivityStore.shared.isLessonDone() || store.words.count >= 3 else { return }
        enqueueSoftCover(.reminderInvite)
    }

    private func considerReminderTime() {
        guard !softCoverQueuedOrPresented(.reminderTime) else { return }
        guard ReminderTiming.suggestion(
            prefs: NotificationPreferences.fromDefaults(),
            notificationsOn: notificationsEnabled
        ) != nil else { return }
        enqueueSoftCover(.reminderTime)
    }

    private func considerWeeklyRecap() {
        guard !softCoverQueuedOrPresented(.weeklyRecap) else { return }
        guard WeeklyRecap.isDue(seenWeek: weeklyRecapSeenWeek) else { return }
        let recap = WeeklyRecap.make(words: store.words, language: languageStore.learningLanguage)
        guard recap.daysStudied > 0 else { return }
        enqueueSoftCover(.weeklyRecap)
    }

    private func enableDailyReminder(hour: Int, minute: Int) {
        let defaults = UserDefaults.standard
        defaults.set(hour, forKey: AppStorageKeys.notifDailyReminderHour)
        defaults.set(minute, forKey: AppStorageKeys.notifDailyReminderMinute)
        defaults.set(true, forKey: AppStorageKeys.notifDailyReminderEnabled)
        let words = store.words
        NotificationManager.shared.requestAuthorization { granted in
            guard granted else { return }
            Task { @MainActor in
                notificationsEnabled = true
                let lastActiveDay = UserDefaults.standard.string(forKey: AppStorageKeys.lastActiveDay) ?? ""
                NotificationManager.shared.rescheduleAll(
                    prefs: NotificationPreferences.fromDefaults(),
                    allWords: words,
                    lastActiveDate: DateFormatting.dayFormatter.date(from: lastActiveDay)
                )
            }
        }
    }

    private func considerStudyExtrasPrompt() {
        guard !hasSeenStudyExtrasPrompt else { return }
        guard !softCoverQueuedOrPresented(.studyExtras) else { return }
        guard store.words.count >= StudyExtrasPrompt.wordThreshold else { return }
        guard StudyExtrasPrompt.hasDisabledExtra else { return }
        enqueueSoftCover(.studyExtras)
    }

    private func considerReviewPrompt() {
        guard !reviewPromptShownThisSession, !proInviteShownThisSession else { return }
        guard presentedSoftCover == nil, activeMilestone == nil, !hardCoverBlocking else { return }
        guard !softCoverQueuedOrPresented(.proInvite) else { return }
        guard !studyExtrasStillDue else { return }
        guard ReviewPrompt.isDue(wordCount: store.words.count, hasRequested: hasRequestedReview) else { return }
        hasRequestedReview = true
        reviewPromptShownThisSession = true
        requestReview()
    }

    private func considerProInvite() {
        guard !isPremium else { return }
        guard !softCoverQueuedOrPresented(.proInvite) else { return }
        guard !reviewPromptShownThisSession else { return }
        guard hasSeenFirstWords || !store.words.isEmpty else { return }
        guard hasSeenCoachMarks || !hasSeenFirstWords else { return }
        guard !studyExtrasStillDue else { return }
        guard ProInvite.isDue(firstUse: UserDefaults.standard.string(forKey: AppStorageKeys.firstUseDate) ?? "", lastPrompt: lastProPromptDate) else { return }
        enqueueSoftCover(.proInvite)
    }

    private var studyExtrasStillDue: Bool {
        !hasSeenStudyExtrasPrompt
            && store.words.count >= StudyExtrasPrompt.wordThreshold
            && StudyExtrasPrompt.hasDisabledExtra
    }

    private func markProPromptSeen() {
        lastProPromptDate = DateFormatting.todayString
        proInviteShownThisSession = true
    }

    private func openPendingSharedCard() {
        if let list = SplashGate.pendingSharedList {
            SplashGate.pendingSharedList = nil
            selectedTab = .home
            sharedList = list
            return
        }
        guard let payload = SplashGate.pendingSharedCard else { return }
        SplashGate.pendingSharedCard = nil
        selectedTab = .home
        sharedCard = payload
    }

    private var hardCoverBlocking: Bool {
        showAddWordView
            || showScanFromShare
            || showWordPacks
            || showDailyLesson
            || showUseWords
            || sharedCard != nil
            || sharedList != nil
            || showAudioLesson
            || showLearningPath
            || showPremiumFromLimit
            || showChallenges
            || showStory
            || showStreakCalendar
    }

    private func softCoverQueuedOrPresented(_ cover: HomeSoftCover) -> Bool {
        presentedSoftCover == cover || softCoverQueue.contains(cover)
    }

    private func enqueueSoftCover(_ cover: HomeSoftCover) {
        HomeSoftCover.enqueue(cover, into: &softCoverQueue, presented: presentedSoftCover)
        presentNextSoftCoverIfNeeded()
    }

    private func presentNextSoftCoverIfNeeded() {
        let blocked = activeMilestone != nil || hardCoverBlocking
        guard let next = HomeSoftCover.next(from: &softCoverQueue, presented: presentedSoftCover, blocked: blocked) else { return }
        presentedSoftCover = next
    }

    private func finishSoftCover(_ cover: HomeSoftCover, advanceAfter: Duration = .milliseconds(400)) {
        switch cover {
        case .firstWords:
            hasSeenFirstWords = true
        case .coachMarks:
            hasSeenCoachMarks = true
        case .reminderInvite:
            hasSeenReminderInvite = true
        case .reminderTime:
            ReminderTiming.markOffered()
        case .weeklyRecap:
            weeklyRecapSeenWeek = WeekProgress.weekKey()
        case .studyExtras:
            hasSeenStudyExtrasPrompt = true
        case .suggestedIntro:
            break
        case .proInvite:
            markProPromptSeen()
        case .motivationalPaywall:
            break
        }
        if presentedSoftCover == cover {
            presentedSoftCover = nil
        }
        Task { @MainActor in
            try? await Task.sleep(for: advanceAfter)
            presentPendingBadgeCelebrationIfNeeded()
            if cover == .firstWords, !hasSeenCoachMarks, !store.words.isEmpty {
                enqueueSoftCover(.coachMarks)
            }
            considerStudyExtrasPrompt()
            considerReviewPrompt()
            considerProInvite()
            presentNextSoftCoverIfNeeded()
        }
    }

    @ViewBuilder
    private func softCoverContent(_ cover: HomeSoftCover) -> some View {
        switch cover {
        case .firstWords:
            FirstWordsView(
                onDone: { finishSoftCover(.firstWords) },
                onScan: {
                    hasSeenFirstWords = true
                    if presentedSoftCover == .firstWords {
                        presentedSoftCover = nil
                    }
                    coachAfterScan = true
                    openScanPage()
                },
                onAddOwn: {
                    hasSeenFirstWords = true
                    if presentedSoftCover == .firstWords {
                        presentedSoftCover = nil
                    }
                    showAddWordView = true
                }
            )
            .environmentObject(themeStore)
            .environmentObject(store)
            .environmentObject(languageStore)
        case .coachMarks:
            CoachMarkView(steps: coachMarkSteps) {
                finishSoftCover(.coachMarks)
            }
            .environmentObject(themeStore)
        case .reminderInvite:
            let time = ReminderInvite.suggestedTime()
            ReminderInvitePage(
                timeText: ReminderInvite.timeText(hour: time.hour, minute: time.minute),
                onRemind: {
                    enableDailyReminder(hour: time.hour, minute: time.minute)
                    finishSoftCover(.reminderInvite)
                },
                onLater: { finishSoftCover(.reminderInvite) }
            )
            .environmentObject(themeStore)
        case .reminderTime:
            let prefs = NotificationPreferences.fromDefaults()
            let time = ReminderTiming.suggestion(prefs: prefs, notificationsOn: true)
                ?? (prefs.dailyReminderHour, prefs.dailyReminderMinute)
            ReminderTimePage(
                currentText: ReminderInvite.timeText(hour: prefs.dailyReminderHour, minute: prefs.dailyReminderMinute),
                suggestedText: ReminderInvite.timeText(hour: time.hour, minute: time.minute),
                onMove: {
                    enableDailyReminder(hour: time.hour, minute: time.minute)
                    Analytics.track("reminder_time_moved")
                    finishSoftCover(.reminderTime)
                },
                onKeep: { finishSoftCover(.reminderTime) }
            )
            .environmentObject(themeStore)
        case .weeklyRecap:
            WeeklyRecapPage(
                recap: WeeklyRecap.make(words: store.words, language: languageStore.learningLanguage),
                onClose: { finishSoftCover(.weeklyRecap) }
            )
            .environmentObject(themeStore)
        case .studyExtras:
            StudyExtrasPromptPage {
                finishSoftCover(.studyExtras)
            }
            .environmentObject(themeStore)
        case .suggestedIntro:
            SuggestedWordsIntroView {
                finishSoftCover(.suggestedIntro)
            }
            .environmentObject(themeStore)
        case .proInvite:
            ProInvitePage(
                onSeePro: {
                    markProPromptSeen()
                    presentedSoftCover = nil
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(400))
                        showPremiumFromLimit = true
                    }
                },
                onLater: {
                    finishSoftCover(.proInvite)
                }
            )
            .environmentObject(themeStore)
        case .motivationalPaywall:
            PremiumView(asWall: true)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
                .onDisappear {
                    finishSoftCover(.motivationalPaywall)
                }
        }
    }

    private func checkSuggestionTrigger() {
        guard network.isConnected else { return }
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let todayCount = store.words.filter { $0.dateAdded >= startOfDay }.count
        guard todayCount > 0, todayCount % 5 == 0, todayCount != lastSuggestionTodayCount else { return }
        lastSuggestionTodayCount = todayCount

        let premium = UserDefaults.standard.bool(forKey: AppStorageKeys.isPremium)
        if premium || DailyLimitsManager.canFetchSuggestions {
            if !premium { DailyLimitsManager.recordSuggestionFetch() }
            Task {
                await suggested.fetchSuggestions(basedOn: store.words, languageStore: languageStore)
            }
        }
    }
}

private struct TabBarSlideInstaller: UIViewControllerRepresentable {
    var hidden: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.setHidden(hidden)
    }

    final class Controller: UIViewController {
        private var hidden = false

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            prepareBar()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            prepareBar()
        }

        func setHidden(_ hidden: Bool) {
            let changed = hidden != self.hidden
            self.hidden = hidden
            TabBarSlideFlag.hidden = hidden
            DispatchQueue.main.async { [weak self] in
                self?.slide(animated: changed)
            }
        }

        @discardableResult
        private func prepareBar() -> UITabBar? {
            guard let bar = tabBarController?.tabBar else { return nil }
            if object_getClass(bar) != SlidingTabBar.self {
                object_setClass(bar, SlidingTabBar.self)
                bar.invalidateIntrinsicContentSize()
                bar.superview?.setNeedsLayout()
            }
            SlidingTabBar.installIcons(on: bar)
            bar.clipsToBounds = false
            return bar
        }

        private func slide(animated: Bool) {
            guard let bar = prepareBar() else { return }
            let shift = bar.bounds.height + 20
            let target: CGAffineTransform = hidden
                ? CGAffineTransform(translationX: 0, y: shift)
                : .identity
            let updates = { bar.transform = target }
            if animated {
                UIView.animate(
                    withDuration: 0.22,
                    delay: 0,
                    options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction],
                    animations: updates
                )
            } else {
                updates()
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func drowordTabBarMinimizeNever() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.never)
        } else {
            self
        }
    }
}

private enum TabBarSlideFlag {
    static var hidden = false
}

private final class SlidingTabBar: UITabBar {
    static func installIcons(on bar: UITabBar) {
        guard let items = bar.items else { return }
        let tabs: [HomeView.Tab] = [.home, .list, .practice, .add]
        for (index, item) in items.enumerated() where tabs.indices.contains(index) {
            item.image = MenuBarIcons.image(for: tabs[index], selected: false)
            item.selectedImage = MenuBarIcons.image(for: tabs[index], selected: true)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        Self.installIcons(on: self)
        guard layer.animation(forKey: "transform") == nil else { return }
        let shift = bounds.height + 20
        transform = TabBarSlideFlag.hidden
            ? CGAffineTransform(translationX: 0, y: shift)
            : .identity
    }
}

final class TabBarVisibility: ObservableObject {
    @Published private(set) var hidden = false
    private var settle: Task<Void, Never>?
    private var pendingHidden: Bool?

    var allowsHide = true

    func report(offset: CGFloat, delta: CGFloat) {
        guard allowsHide else {
            show()
            return
        }
        let wantsHidden: Bool
        if offset <= 4 || delta < -0.5 {
            wantsHidden = false
        } else if delta > 1 {
            wantsHidden = true
        } else {
            return
        }
        if wantsHidden == hidden, pendingHidden == nil { return }
        if pendingHidden == wantsHidden { return }

        pendingHidden = wantsHidden
        settle?.cancel()
        settle = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(180))
            } catch {
                return
            }
            pendingHidden = nil
            settle = nil
            setHidden(wantsHidden)
        }
    }

    func show() {
        settle?.cancel()
        settle = nil
        pendingHidden = nil
        setHidden(false)
    }

    func hide() {
        settle?.cancel()
        settle = nil
        pendingHidden = nil
        setHidden(true)
    }

    private func setHidden(_ value: Bool) {
        guard hidden != value else { return }
        hidden = value
    }
}

private struct HideMenuOnScrollDown: ViewModifier {
    let visibility: TabBarVisibility

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { previous, next in
            visibility.report(offset: next, delta: next - previous)
        }
    }
}

extension View {
    func hidesMenuOnScrollDown(_ visibility: TabBarVisibility) -> some View {
        modifier(HideMenuOnScrollDown(visibility: visibility))
    }
}

#Preview {
    HomeView()
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
        .environmentObject(BadgeStore())
        .environmentObject(SuggestedWordsStore())
        .environmentObject(StudyTimeTracker.shared)
}
