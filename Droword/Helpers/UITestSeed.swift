import Foundation

@MainActor
enum UITestSeed {
    nonisolated static let flag = "-uiTesting"
    static let noAIFlag = "-uiTestingNoAI"
    static let russianFlag = "-uiTestingRussian"
    static let native = "English"

    static var learning: String {
        ProcessInfo.processInfo.arguments.contains(russianFlag) ? "Русский" : "Français"
    }

    nonisolated static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(flag)
    }

    static let freshFlag = "-uiTestingFresh"

    static func applyIfNeeded() {
        guard isActive else { return }
        if ProcessInfo.processInfo.arguments.contains(freshFlag) {
            wipeEverything()
            return
        }
        SplashGate.skip = true
        seedDefaults()
        if MarketingSeed.isActive {
            MarketingSeed.apply()
            return
        }
        seedProfile()
        seedWords()
        seedPath()
        seedPack()
        UserDefaults.standard.removeObject(forKey: "dailyLimits.translations")
        if ProcessInfo.processInfo.arguments.contains(noAIFlag) {
            while DailyLimitsManager.canTranslate {
                DailyLimitsManager.recordTranslation()
            }
        }
    }

    private static func wipeEverything() {
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        UserDefaults(suiteName: appGroupID)?.removePersistentDomain(forName: appGroupID)
        let fm = FileManager.default
        var folders = fm.urls(for: .documentDirectory, in: .userDomainMask)
        if let group = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            folders.append(group)
        }
        for folder in folders {
            for name in ["words.json", "words_backup.json"] {
                try? fm.removeItem(at: folder.appendingPathComponent(name))
            }
        }
        UserDefaults.standard.set(false, forKey: AppStorageKeys.analyticsEnabled)
    }

    private static func seedDefaults() {
        let defaults = UserDefaults.standard
        let shared = UserDefaults(suiteName: appGroupID)
        for store in [defaults, shared].compactMap({ $0 }) {
            store.set(native, forKey: "nativeLanguage")
            store.set(learning, forKey: "learningLanguage")
        }
        if let levels = try? JSONEncoder().encode([learning: "A1"]) {
            defaults.set(levels, forKey: "learningLevelsByLanguage")
        }
        let flags = [
            AppStorageKeys.hasCompletedOnboarding,
            AppStorageKeys.hasSeenFirstWords,
            AppStorageKeys.hasSeenCoachMarks,
            AppStorageKeys.hasSeenStudyExtrasPrompt,
            AppStorageKeys.hasSeenReminderInvite,
            AppStorageKeys.hasSeenSuggestedIntro,
            AppStorageKeys.hasRequestedReview,
            AppStorageKeys.hasSeenReviewPaywall,
            AppStorageKeys.hasSeenPerfectQuizPaywall,
            AppStorageKeys.hasSeenReactionHint,
            AppStorageKeys.hasEverAddedWord
        ]
        for key in flags { defaults.set(true, forKey: key) }
        WordsICloudSync.isEnabled = false
        defaults.removeObject(forKey: AppStorageKeys.appLanguage)
        defaults.set(false, forKey: AppStorageKeys.isPremium)
        defaults.set(true, forKey: AppStorageKeys.showWordPacks)
        defaults.set(false, forKey: AppStorageKeys.notifGlobalEnabled)
        defaults.set(false, forKey: AppStorageKeys.analyticsEnabled)
        defaults.set(false, forKey: AppStorageKeys.seasonalEffectsEnabled)
        defaults.set(DateFormatting.todayString, forKey: AppStorageKeys.lastProPromptDate)
        defaults.set(DateFormatting.todayString, forKey: AppStorageKeys.reminderTimeOfferedDay)
        defaults.set(WeekProgress.weekKey(), forKey: AppStorageKeys.weeklyRecapSeenWeek)
        defaults.set(DateFormatting.todayString, forKey: AppStorageKeys.dailyLessonCelebratedDay)
        defaults.set(DateFormatting.todayString, forKey: AppStorageKeys.weekStripCelebratedDay)
        defaults.set(50, forKey: AppStorageKeys.lastCelebratedWordCount)
        defaults.removeObject(forKey: AppStorageKeys.dailyLessonDoneDismissedDay)
    }

    private static func seedProfile() {
        let defaults = UserDefaults.standard
        defaults.set("Alex", forKey: AppStorageKeys.userName)
        defaults.set(false, forKey: AppStorageKeys.showHomeReading)
        if let start = Calendar.current.date(byAdding: .day, value: -32, to: Date()) {
            defaults.set(DateFormatting.dayFormatter.string(from: start), forKey: AppStorageKeys.firstUseDate)
        }
        for key in ["studyActivity.days", "StudyTimeTracker.sessions", "TagStore.tags", AppStorageKeys.studyTimeLog] {
            defaults.removeObject(forKey: key)
        }
    }

    private static func seedWords() {
        let pairs = [
            ("la plage", "beach"), ("le pain", "bread"), ("la maison", "house"), ("le chat", "cat"),
            ("la pomme", "apple"), ("le livre", "book"), ("la voiture", "car"), ("le jardin", "garden")
        ]
        let due = Date().addingTimeInterval(-3600)
        let words = pairs.enumerated().map { index, pair in
            StoredWord(
                word: pair.0,
                type: "noun",
                translation: pair.1,
                example: "J'aime \(pair.0).",
                dateAdded: Date().addingTimeInterval(TimeInterval(-86400 - index * 60)),
                fromLanguage: learning,
                toLanguage: native,
                intervalDays: 1,
                repetitions: 1,
                dueDate: due,
                formsResolved: true,
                introduced: true
            )
        }
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = try? JSONEncoder().encode(words) {
            try? data.write(to: container.appendingPathComponent("words.json"), options: .atomic)
        }
    }

    static let packWords = [
        StarterWord(word: "la lune", translation: "moon", type: "noun", transcription: nil, example: "La lune brille."),
        StarterWord(word: "le soleil", translation: "sun", type: "noun", transcription: nil, example: "Le soleil est chaud."),
        StarterWord(word: "l'étoile", translation: "star", type: "noun", transcription: nil, example: "Une étoile brille.")
    ]

    private static func seedPack() {
        WordPackStore.shared.store(packWords, pack: "basics", learning: learning, native: native)
    }

    static let firstStep = PathStep(id: "articles", kind: .grammar, title: "Le, la, les", goal: "Pick the right article")

    private static func seedPath() {
        var state = LearningPathState()
        state.level = "A1"
        state.native = native
        state.steps = [
            firstStep,
            PathStep(id: "etre", kind: .grammar, title: "Être", goal: ""),
            PathStep(id: "cafe", kind: .phrases, title: "Au café", goal: "")
        ]
        state.contents[firstStep.id] = StepContent(
            explanation: "Le is for masculine words, la for feminine ones.",
            examples: [.init(text: "la plage", translation: "the beach")],
            dialog: [],
            exercises: [
                .init(type: .choice, prompt: "the beach", options: ["la plage", "le plage"], answer: "la plage", why: "Plage is feminine."),
                .init(type: .choice, prompt: "the bread", options: ["le pain", "la pain"], answer: "le pain", why: "Pain is masculine.")
            ],
            words: [],
            question: "Qu'est-ce que tu aimes ?",
            questionHint: "J'aime…"
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: AppStorageKeys.learningPath(for: learning))
        }
    }
}
