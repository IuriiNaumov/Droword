import Foundation
import Testing
@testable import Droword

@MainActor
struct TrialPeriodTests {
    private let calendar = Calendar.current
    private let start = TestWords.date("2026-03-01 21:30")

    private var startDay: String { DateFormatting.dayFormatter.string(from: start) }

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        let base = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: start)) ?? start
        return calendar.date(byAdding: .hour, value: hour, to: base) ?? base
    }

    @Test func lastsExactlySevenDays() {
        #expect(TrialPeriod.daysRemaining(startDay: startDay, now: start) == 7)
        #expect(TrialPeriod.daysRemaining(startDay: startDay, now: day(1)) == 6)
        #expect(TrialPeriod.daysRemaining(startDay: startDay, now: day(6, hour: 23)) == 1)
        #expect(TrialPeriod.isActive(startDay: startDay, now: day(6, hour: 23)))
        #expect(!TrialPeriod.isActive(startDay: startDay, now: day(7, hour: 0)))
        #expect(TrialPeriod.daysRemaining(startDay: startDay, now: day(7)) == nil)
    }

    @Test func screensAndAccessAgreeEveryDay() {
        for offset in -1...10 {
            let now = day(offset)
            let active = TrialPeriod.isActive(startDay: startDay, now: now)
            #expect(active == (TrialPeriod.daysRemaining(startDay: startDay, now: now) != nil))
        }
    }

    @Test func brokenDatesNeverGrantPro() {
        #expect(!TrialPeriod.isActive(startDay: "", now: start))
        #expect(!TrialPeriod.isActive(startDay: "soon", now: start))
        #expect(!TrialPeriod.isActive(startDay: startDay, now: day(-1)))
    }

    @Test func purchaseOrTrialDecidesPro() {
        let defaults = TestWords.isolatedDefaults()
        #expect(TrialPeriod.premiumAfterRefresh(hasPurchase: true, defaults: defaults, now: day(30)))
        #expect(!TrialPeriod.premiumAfterRefresh(hasPurchase: false, defaults: defaults, now: day(0)))
        defaults.set(true, forKey: AppStorageKeys.hasUsedTrial)
        defaults.set(startDay, forKey: AppStorageKeys.trialStartDate)
        #expect(TrialPeriod.premiumAfterRefresh(hasPurchase: false, defaults: defaults, now: day(3)))
        #expect(!TrialPeriod.premiumAfterRefresh(hasPurchase: false, defaults: defaults, now: day(7)))
    }

    @Test func reinstallKeepsTheTrialFromTheKeychain() {
        let defaults = TestWords.isolatedDefaults()
        TrialPeriod.reconcile(keychainStart: startDay, defaults: defaults, now: day(2))
        #expect(defaults.bool(forKey: AppStorageKeys.hasUsedTrial))
        #expect(defaults.string(forKey: AppStorageKeys.trialStartDate) == startDay)
        #expect(defaults.bool(forKey: AppStorageKeys.isPremium))

        let late = TestWords.isolatedDefaults()
        TrialPeriod.reconcile(keychainStart: startDay, defaults: late, now: day(9))
        #expect(late.bool(forKey: AppStorageKeys.hasUsedTrial))
        #expect(!late.bool(forKey: AppStorageKeys.isPremium))
    }

    @Test func endingTheTrialLocksThemesAndSeasonalEffects() {
        let defaults = TestWords.isolatedDefaults()
        defaults.set(true, forKey: AppStorageKeys.hasUsedTrial)
        defaults.set(startDay, forKey: AppStorageKeys.trialStartDate)
        defaults.set(true, forKey: AppStorageKeys.isPremium)
        defaults.set(true, forKey: AppStorageKeys.seasonalEffectsEnabled)
        defaults.set("duolingo", forKey: TrialPeriod.paletteKey)

        TrialPeriod.reconcile(keychainStart: nil, defaults: defaults, now: day(5))
        #expect(defaults.bool(forKey: AppStorageKeys.isPremium))
        #expect(defaults.string(forKey: TrialPeriod.paletteKey) == "duolingo")

        TrialPeriod.reconcile(keychainStart: nil, defaults: defaults, now: day(8))
        #expect(!defaults.bool(forKey: AppStorageKeys.isPremium))
        #expect(!defaults.bool(forKey: AppStorageKeys.seasonalEffectsEnabled))
        #expect(defaults.string(forKey: TrialPeriod.paletteKey) == ThemeStore.Palette.colorful.rawValue)
    }

    @Test func subscribersKeepProAfterTheTrial() {
        let defaults = TestWords.isolatedDefaults()
        defaults.set(true, forKey: AppStorageKeys.hasUsedTrial)
        defaults.set(startDay, forKey: AppStorageKeys.trialStartDate)
        defaults.set(true, forKey: AppStorageKeys.hasRealPurchase)
        defaults.set(true, forKey: AppStorageKeys.isPremium)
        defaults.set("duolingo", forKey: TrialPeriod.paletteKey)
        TrialPeriod.reconcile(keychainStart: nil, defaults: defaults, now: day(40))
        #expect(defaults.bool(forKey: AppStorageKeys.isPremium))
        #expect(defaults.string(forKey: TrialPeriod.paletteKey) == "duolingo")
    }
}

@MainActor
struct WordsStorePersistenceTests {
    private func folder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("droword-store-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func store(in folder: URL, defaults: UserDefaults, legacy: UserDefaults = TestWords.isolatedDefaults()) -> WordsStore {
        WordsStore(directory: folder, sharedDefaults: defaults, legacyDefaults: legacy, syncsWithICloud: false)
    }

    private func write(_ words: [StoredWord], to url: URL) throws {
        try JSONEncoder().encode(words).write(to: url)
    }

    private func readWords(_ url: URL) -> [StoredWord]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([StoredWord].self, from: data)
    }

    @Test func flushWritesTheDictionaryRightAway() throws {
        let dir = folder()
        let defaults = TestWords.isolatedDefaults()
        try write([TestWords.make("le chat", introduced: true)], to: dir.appendingPathComponent("words.json"))

        let first = store(in: dir, defaults: defaults)
        var word = try #require(first.words.first)
        word.translation = "кот"
        first.update(word)
        first.flushPendingSave()

        let onDisk = readWords(dir.appendingPathComponent("words.json"))
        #expect(onDisk?.first?.translation == "кот")
        #expect(readWords(dir.appendingPathComponent("words_backup.json"))?.first?.translation == "кот")

        let reopened = store(in: dir, defaults: defaults)
        #expect(reopened.words.map(\.translation) == ["кот"])
    }

    @Test func anUnreadableFileFallsBackToTheBackupAndIsKept() throws {
        let dir = folder()
        try Data("{ not json".utf8).write(to: dir.appendingPathComponent("words.json"))
        try write([TestWords.make("la maison")], to: dir.appendingPathComponent("words_backup.json"))

        let restored = store(in: dir, defaults: TestWords.isolatedDefaults())
        #expect(restored.words.map(\.word) == ["la maison"])
        let kept = try Data(contentsOf: dir.appendingPathComponent("words_unreadable.json"))
        #expect(String(decoding: kept, as: UTF8.self) == "{ not json")
    }

    @Test func oldInstallsMoveFromUserDefaultsIntoTheFile() throws {
        let dir = folder()
        let legacy = TestWords.isolatedDefaults()
        let defaults = TestWords.isolatedDefaults()
        legacy.set(try JSONEncoder().encode([TestWords.make("el pan", repetitions: 2, intervalDays: 3)]), forKey: "WordsStore.words")
        legacy.set(42, forKey: "WordsStore.totalWordsAdded")

        let migrated = store(in: dir, defaults: defaults, legacy: legacy)
        #expect(migrated.words.map(\.word) == ["el pan"])
        #expect(migrated.words.first?.repetitions == 2)
        #expect(migrated.totalWordsAdded == 42)
        #expect(readWords(dir.appendingPathComponent("words.json"))?.map(\.word) == ["el pan"])

        let again = store(in: dir, defaults: defaults, legacy: legacy)
        #expect(again.words.count == 1)
    }

    @Test func widgetSnapshotNeverReplacesTheDictionary() throws {
        let dir = folder()
        let defaults = TestWords.isolatedDefaults()
        try write([TestWords.make("le livre", introduced: true)], to: dir.appendingPathComponent("words.json"))
        let first = store(in: dir, defaults: defaults)
        first.flushPendingSave()

        try FileManager.default.removeItem(at: dir.appendingPathComponent("words.json"))
        let reopened = store(in: dir, defaults: defaults)
        #expect(reopened.words.map(\.word) == ["le livre"])
        #expect(reopened.words.first?.type == "noun")
    }

    @Test func reloadPicksUpChangesFromTheShareExtension() throws {
        let dir = folder()
        let defaults = TestWords.isolatedDefaults()
        let file = dir.appendingPathComponent("words.json")
        try write([TestWords.make("un")], to: file)
        let live = store(in: dir, defaults: defaults)
        #expect(live.words.count == 1)

        try write([TestWords.make("un"), TestWords.make("deux")], to: file)
        live.reloadFromDisk(force: true)
        #expect(live.words.map(\.word) == ["un", "deux"])
    }
}

@MainActor
struct EnrichmentTests {
    @Test func onlyWordsWaitingForAIAreQueued() {
        var waiting = TestWords.make("la mer", translation: nil)
        waiting.needsEnrichment = true
        var blank = TestWords.make("  ", translation: nil)
        blank.needsEnrichment = true
        let done = TestWords.make("le ciel")
        #expect(WordEnrichmentService.pending(in: [waiting, blank, done]).map(\.word) == ["la mer"])
    }

    @Test func aWordIsFilledInItsOwnLanguagesAfterASwitch() {
        let languages = LanguageStore()
        let savedLearning = languages.learningLanguage
        defer { languages.learningLanguage = savedLearning }
        languages.learningLanguage = "Español"

        let french = TestWords.make("la mer", language: "Français")
        let pair = WordEnrichmentService.languages(for: french, languageStore: languages)
        #expect(pair.learning == "Français")
        #expect(pair.native == TestWords.native)
    }
}
