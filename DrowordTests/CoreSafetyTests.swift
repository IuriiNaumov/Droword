import Foundation
import Testing
@testable import Droword

@MainActor
@Suite(.serialized)
struct DailyLimitsTests {
    private static let keys = [
        "dailyLimits.date", "dailyLimits.translations", "dailyLimits.tts", "dailyLimits.ttsHeard",
        "dailyLimits.goldenFetches", "dailyLimits.photoScans", "dailyLimits.stories", "dailyLimits.newWords",
        AppStorageKeys.firstUseDate
    ]

    private func withCleanLimits(_ body: () -> Void) {
        let defaults = UserDefaults.standard
        let saved = Self.keys.map { ($0, defaults.object(forKey: $0)) }
        defer {
            for (key, value) in saved {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        Self.keys.forEach { defaults.removeObject(forKey: $0) }
        body()
    }

    @Test func freeTranslationsAreTenForTheFirstWeekThenFive() {
        let start = TestWords.date("2026-03-01 10:00")
        let calendar = Calendar(identifier: .gregorian)
        func limit(afterDays days: Int) -> Int {
            let now = calendar.date(byAdding: .day, value: days, to: start) ?? start
            return TranslationLimits.maxFreeTranslations(firstUse: start, now: now, calendar: calendar)
        }
        #expect(limit(afterDays: 0) == 10)
        #expect(limit(afterDays: 6) == 10)
        #expect(limit(afterDays: 7) == 5)
        #expect(limit(afterDays: 40) == 5)
    }

    @Test func translationsRunOutAtTheCap() {
        withCleanLimits {
            let cap = DailyLimitsManager.maxFreeTranslations
            #expect(DailyLimitsManager.translationsRemaining == cap)
            for _ in 0..<cap {
                #expect(DailyLimitsManager.canTranslate)
                DailyLimitsManager.recordTranslation()
            }
            #expect(!DailyLimitsManager.canTranslate)
            #expect(DailyLimitsManager.translationsRemaining == 0)
        }
    }

    @Test func replayingTheSameTextDoesNotSpendVoice() {
        withCleanLimits {
            DailyLimitsManager.recordTTS(for: "Bonjour")
            DailyLimitsManager.recordTTS(for: "  bonjour ")
            #expect(DailyLimitsManager.ttsUsedToday == 1)

            for index in 1..<DailyLimitsManager.maxFreeTTS {
                DailyLimitsManager.recordTTS(for: "mot \(index)")
            }
            #expect(DailyLimitsManager.ttsRemaining == 0)
            #expect(DailyLimitsManager.canPlayTTS(for: "BONJOUR"))
            #expect(!DailyLimitsManager.canPlayTTS(for: "nouveau"))
            #expect(DailyLimitsManager.isTTSLocked(for: "nouveau", isPremium: false))
            #expect(!DailyLimitsManager.isTTSLocked(for: "nouveau", isPremium: true))
        }
    }

    @Test func otherCapsMatchThePaywall() {
        withCleanLimits {
            for _ in 0..<4 { DailyLimitsManager.recordSuggestionFetch() }
            #expect(!DailyLimitsManager.canFetchSuggestions)
            for _ in 0..<3 { DailyLimitsManager.recordPhotoScan() }
            #expect(!DailyLimitsManager.canScanPhoto)
            DailyLimitsManager.recordStory()
            #expect(DailyLimitsManager.storiesRemaining == 1)
            DailyLimitsManager.recordStory()
            #expect(!DailyLimitsManager.canGenerateStory)
            DailyLimitsManager.recordNewWordsIntroduced(10)
            #expect(DailyLimitsManager.newWordsRemainingToday == 2)
            DailyLimitsManager.recordNewWordsIntroduced(5)
            #expect(DailyLimitsManager.newWordsRemainingToday == 0)
        }
    }

    @Test func everythingResetsOnANewDay() {
        withCleanLimits {
            let defaults = UserDefaults.standard
            defaults.set("2000-01-01", forKey: "dailyLimits.date")
            defaults.set(99, forKey: "dailyLimits.translations")
            defaults.set(99, forKey: "dailyLimits.tts")
            defaults.set(["old"], forKey: "dailyLimits.ttsHeard")
            defaults.set(99, forKey: "dailyLimits.stories")
            #expect(DailyLimitsManager.translationsUsedToday == 0)
            #expect(DailyLimitsManager.ttsUsedToday == 0)
            #expect(!DailyLimitsManager.hasHeardTTS("old"))
            #expect(DailyLimitsManager.canGenerateStory)
        }
    }
}

struct AnswerMatchingTests {
    @Test func exactIgnoresCaseSpacesAndYo() {
        #expect(QuizAnswerMatching.isExactMatch("  Ёлка ", expected: "елка"))
        #expect(QuizAnswerMatching.isExactMatch("la pomme", expected: "La Pomme"))
        #expect(QuizAnswerMatching.isExactMatch("lapomme", expected: "la pomme"))
        #expect(!QuizAnswerMatching.isExactMatch("pomme", expected: "la pomme"))
    }

    @Test func smallTyposCountAsAlmost() {
        #expect(QuizAnswerMatching.isAlmostMatch("bonjur", expected: "bonjour"))
        #expect(QuizAnswerMatching.isAlmostMatch("cafe", expected: "café"))
        #expect(QuizAnswerMatching.isAlmostMatch("bibliotek", expected: "bibliothèque") == false)
        #expect(QuizAnswerMatching.isAlmostMatch("restaurnat", expected: "restaurant"))
    }

    @Test func emptyOrExactIsNeverAlmost() {
        #expect(!QuizAnswerMatching.isAlmostMatch("", expected: "chat"))
        #expect(!QuizAnswerMatching.isAlmostMatch("chat", expected: ""))
        #expect(!QuizAnswerMatching.isAlmostMatch("Chat", expected: "chat"))
        #expect(!QuizAnswerMatching.isAlmostMatch("maison", expected: "chat"))
    }
}

@MainActor
struct StoredWordStorageTests {
    @Test func roundTripKeepsEverything() throws {
        var word = TestWords.make("la plage", introduced: true, repetitions: 3, intervalDays: 6, lapses: 1, dueDate: TestWords.date("2026-04-01 09:00"))
        word.examples = [word.example ?? ""]
        word.collocations = ["à la plage"]
        word.reaction = "🌊"
        word.context = "On va à la plage."
        let data = try JSONEncoder().encode([word])
        let decoded = try JSONDecoder().decode([StoredWord].self, from: data)
        #expect(decoded == [word])
    }

    @Test func oldFilesStillLoad() throws {
        let id = UUID()
        let legacy = #"""
        [{"id":"\#(id.uuidString)","word":"chat","type":"noun","translation":"кот","fromLanguage":"Français","toLanguage":"Русский","examples":["Le chat dort."],"repetitions":2,"intervalDays":3}]
        """#
        let words = try JSONDecoder().decode([StoredWord].self, from: Data(legacy.utf8))
        let word = try #require(words.first)
        #expect(word.id == id)
        #expect(word.example == "Le chat dort.")
        #expect(word.introduced)
        #expect(word.easeFactor == 2.5)
        #expect(word.lapses == 0)
        #expect(word.collocations.isEmpty)
        #expect(!word.needsEnrichment)
    }

    @Test func unseenLegacyWordsAreNotIntroduced() throws {
        let legacy = #"[{"id":"\#(UUID().uuidString)","word":"chien","type":"noun","fromLanguage":"Français","toLanguage":"Русский"}]"#
        let word = try #require(try JSONDecoder().decode([StoredWord].self, from: Data(legacy.utf8)).first)
        #expect(!word.introduced)
        #expect(word.translation == nil)
        #expect(word.examples.isEmpty)
    }

    @Test func gradesFromWidgetWatchAndNotificationsUseTheScheduler() {
        let word = TestWords.make("chat", introduced: true, repetitions: 2, intervalDays: 6, dueDate: Date())
        let now = TestWords.date("2026-05-01 12:00")

        let knew = ReviewInbox.graded(word, by: .init(id: word.id, remembered: true, date: now))
        #expect(knew?.repetitions == 3)
        #expect((knew?.dueDate ?? now) > now.addingTimeInterval(86_400))

        let forgot = ReviewInbox.graded(word, by: .init(id: word.id, remembered: false, date: now))
        #expect(forgot?.repetitions == 0)
        #expect(forgot?.lapses == 1)
        #expect(forgot?.dueDate == now.addingTimeInterval(600))

        let fresh = TestWords.make("chien")
        #expect(ReviewInbox.graded(fresh, by: .init(id: fresh.id, remembered: true, date: now)) == nil)
        #expect(ReviewInbox.graded(word, by: .init(id: UUID(), remembered: true, date: now)) == nil)
    }

    @Test func iCloudCopyWinsOnlyWhenNewer() {
        let now = Date()
        #expect(WordsICloudSync.remoteWins(remote: now, local: nil))
        #expect(WordsICloudSync.remoteWins(remote: now, local: now.addingTimeInterval(-60)))
        #expect(!WordsICloudSync.remoteWins(remote: now, local: now))
        #expect(!WordsICloudSync.remoteWins(remote: now.addingTimeInterval(-60), local: now))
    }
}

@MainActor
struct DictionaryCSVTests {
    @Test func exportThenImportKeepsReviewState() throws {
        var word = TestWords.make("pomme, rouge", translation: "яблоко \"красное\"", language: "Français", introduced: true, repetitions: 4, intervalDays: 12, lapses: 2, dueDate: TestWords.date("2026-06-10 00:00"))
        word.tag = "Food"
        word.easeFactor = 2.36
        let csv = DictionaryCSV.export([word])

        let imported = try DictionaryCSV.words(from: csv, existing: [], learningLanguage: "Deutsch", nativeLanguage: "English").get()
        let back = try #require(imported.first)
        #expect(back.word == "pomme, rouge")
        #expect(back.translation == "яблоко \"красное\"")
        #expect(back.fromLanguage == "Français")
        #expect(back.toLanguage == TestWords.native)
        #expect(back.tag == "Food")
        #expect(back.easeFactor == 2.36)
        #expect(back.intervalDays == 12)
        #expect(back.repetitions == 4)
        #expect(back.lapses == 2)
        #expect(back.introduced)
        #expect(DateFormatting.dayFormatter.string(from: back.dueDate ?? .distantPast) == "2026-06-10")
        #expect(!back.needsEnrichment)
    }

    @Test func ankiStyleFilesGetTheLearningLanguage() throws {
        let csv = "Front,Back\r\nla mer,море\r\nle vent,\r\n"
        let words = try DictionaryCSV.words(from: csv, existing: [], learningLanguage: "Français", nativeLanguage: "Русский").get()
        #expect(words.map(\.word) == ["la mer", "le vent"])
        #expect(words.allSatisfy { $0.fromLanguage == "Français" && $0.toLanguage == "Русский" })
        #expect(words[0].translation == "море")
        #expect(!words[0].needsEnrichment)
        #expect(words[1].needsEnrichment)
        #expect(words.allSatisfy { !$0.introduced })
    }

    @Test func skipsWordsAlreadySavedAndDuplicates() throws {
        let existing = [TestWords.make("Chat", language: "Français")]
        let csv = "Word,Translation\nchat,кот\nchien,собака\nCHIEN,пёс\n,пусто\n"
        let words = try DictionaryCSV.words(from: csv, existing: existing, learningLanguage: "Français", nativeLanguage: "Русский").get()
        #expect(words.map(\.word) == ["chien"])
    }

    @Test func explainsBadFiles() {
        #expect(DictionaryCSV.words(from: "", existing: [], learningLanguage: "A", nativeLanguage: "B") == .failure(.empty))
        #expect(DictionaryCSV.words(from: "Word\n", existing: [], learningLanguage: "A", nativeLanguage: "B") == .failure(.empty))
        #expect(DictionaryCSV.words(from: "Foo,Bar\nx,y\n", existing: [], learningLanguage: "A", nativeLanguage: "B") == .failure(.noWordColumn))
    }

    @Test func quotedFieldsKeepCommasQuotesAndNewlines() {
        let rows = DictionaryCSV.parseRows("a,\"b, c\",\"say \"\"hi\"\"\",\"two\nlines\"\nnext,row")
        #expect(rows == [["a", "b, c", "say \"hi\"", "two\nlines"], ["next", "row"]])
    }
}

struct AutoLevelTests {
    @Test func movesOneStepOnStrongOrWeakScores() {
        #expect(LanguageStore.autoLevel(current: "A1", score: 0.8)?.level == "A2")
        #expect(LanguageStore.autoLevel(current: "A1", score: 0.8)?.score == 0.55)
        #expect(LanguageStore.autoLevel(current: "B2", score: 0.2)?.level == "B1")
        #expect(LanguageStore.autoLevel(current: "B2", score: 0.2)?.score == 0.45)
        #expect(LanguageStore.autoLevel(current: "B1", score: 0.5) == nil)
    }

    @Test func staysInsideTheLadder() {
        #expect(LanguageStore.autoLevel(current: "C2", score: 0.99) == nil)
        #expect(LanguageStore.autoLevel(current: "A1", score: 0.0) == nil)
        #expect(LanguageStore.autoLevel(current: "Z9", score: 0.9) == nil)
    }
}

@MainActor
@Suite(.serialized)
struct NotificationCopyTests {
    private let locales = ["en", "ru", "de", "es", "fr", "it", "pt-PT", "ja", "ko", "ar", "zh-Hans", "zh-Hant"]

    private func clean(_ message: NotificationCopy.Message, _ context: String) {
        for text in [message.title, message.body] {
            #expect(!text.isEmpty, "\(context)")
            #expect(!text.contains("{") && !text.contains("}"), "\(context): \(text)")
        }
    }

    @Test func everyLineIsFilledInEveryLanguage() {
        defer { NotificationCopy.languageOverride = nil }
        let word = NotificationCopy.SampleWord(text: "la plage", meaning: "пляж")
        let path = NotificationCopy.PathInfo(number: 4, title: "Passé composé", weakTopic: "Артикли")
        for code in locales {
            NotificationCopy.languageOverride = code
            for day in 0..<8 {
                for hour in [7, 13, 19, 23] {
                    clean(NotificationCopy.daily(dueCount: 5, word: word, hour: hour, day: day), "\(code) daily \(day) \(hour)")
                    clean(NotificationCopy.daily(dueCount: 0, word: nil, hour: hour, day: day), "\(code) daily empty \(day) \(hour)")
                    clean(NotificationCopy.daily(dueCount: 1, word: word, hour: hour, day: day, path: path), "\(code) daily path \(day)")
                }
            }
            for index in 0..<12 {
                clean(NotificationCopy.reviewDue(count: index + 1, word: index.isMultiple(of: 2) ? "chat" : nil, index: index), "\(code) due \(index)")
                clean(NotificationCopy.inactivity(atIndex: index, totalWords: 48, word: index.isMultiple(of: 2) ? "chat" : nil), "\(code) inactivity \(index)")
            }
            clean(NotificationCopy.goal(), "\(code) goal")
            clean(NotificationCopy.quizAsk(meaning: "пляж", day: 3), "\(code) quiz")
        }
    }

    @Test func pathDaysOpenThePath() {
        defer { NotificationCopy.languageOverride = nil }
        NotificationCopy.languageOverride = "en"
        let path = NotificationCopy.PathInfo(number: 4, title: "Passé composé")
        let opening = (0..<4).map { NotificationCopy.daily(dueCount: 3, word: nil, hour: 9, day: $0, path: path).opensPath }
        #expect(opening.contains(true))
        #expect(opening[2] == false)
        #expect(NotificationCopy.daily(dueCount: 3, word: nil, hour: 9, day: 0).opensPath == false)
    }

    @Test func meaningsAreShortAndClean() {
        #expect(NotificationCopy.quizMeaning("пляж; берег") == "пляж")
        #expect(NotificationCopy.quizMeaning("  ") == nil)
        #expect(NotificationCopy.quizMeaning(String(repeating: "а", count: 41)) == nil)
        #expect(NotificationCopy.quizAnswer(transcription: "plaʒ", meaning: "пляж").hasPrefix("[plaʒ] · пляж"))
    }
}

@MainActor
struct BadgeTests {
    @Test func eachBadgeCelebratesOnce() {
        let store = BadgeStore(defaults: TestWords.isolatedDefaults())
        store.checkForNewUnlocks(totalWords: 0)
        #expect(store.pendingCelebration == nil)

        store.checkForNewUnlocks(totalWords: 12)
        #expect(store.pendingCelebration?.id == "words.10")
        store.dismissPendingCelebration()
        store.checkForNewUnlocks(totalWords: 12)
        #expect(store.pendingCelebration == nil)

        store.markCelebrated(ids: ["words.25"])
        store.checkForNewUnlocks(totalWords: 30)
        #expect(store.pendingCelebration == nil)
    }

    @Test func existingProgressIsNotCelebratedOnFirstLaunch() {
        let defaults = TestWords.isolatedDefaults()
        defaults.set(12, forKey: "badge.quizCompletions")
        let store = BadgeStore(defaults: defaults)
        store.checkForNewUnlocks(totalWords: 60)
        #expect(store.pendingCelebration == nil)

        for _ in 0..<38 { store.recordQuizCompletion() }
        store.checkForNewUnlocks(totalWords: 60)
        #expect(store.pendingCelebration?.id == "quiz.50")
    }

    @Test func countersPersist() {
        let defaults = TestWords.isolatedDefaults()
        let first = BadgeStore(defaults: defaults)
        first.recordSuggestedWordAccepted()
        first.recordDailyGoalCompletion()
        let second = BadgeStore(defaults: defaults)
        #expect(second.suggestedWordsAccepted == 1)
        #expect(second.dailyGoalCompletions == 1)
    }
}
