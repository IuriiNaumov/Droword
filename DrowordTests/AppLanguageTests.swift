import Foundation
import Testing
@testable import Droword

@MainActor
struct AppLanguageTests {
    @Test func nativeNamesMapToInterfaceLanguages() {
        #expect(AppLanguage.code(forNative: "Русский") == "ru")
        #expect(AppLanguage.code(forNative: "Português") == "pt-PT")
        #expect(AppLanguage.code(forNative: "中文") == "zh-Hans")
        #expect(AppLanguage.code(forNative: "Українська") == nil)
        #expect(!AppLanguage.offersSwitch(toNative: "Українська"))
    }

    @Test func switchingRelocalizesWithoutRestart() {
        defer { AppLanguage.follow(native: "Українська") }

        AppLanguage.follow(native: "Русский")
        #expect(AppLanguage.code == "ru")
        #expect(!AppLanguage.offersSwitch(toNative: "Русский"))
        #expect(AppLanguage.offersSwitch(toNative: "Deutsch"))
        #expect(String(localized: "Your path") == "Твой путь")
        #expect(WordTypeLabel.display("Noun") == "существительное")
        #expect(AppLanguage.locale.language.languageCode?.identifier == "ru")
        #expect(AppLanguage.locale.region == Locale.current.region)

        AppLanguage.follow(native: "Deutsch")
        #expect(AppLanguage.code == "de")

        AppLanguage.follow(native: "Українська")
        #expect(UserDefaults.standard.string(forKey: AppStorageKeys.appLanguage) == nil)
    }

    @Test func unknownWordTypesStayAsTheyAre() {
        #expect(WordTypeLabel.display("  verbe pronominal ") == "verbe pronominal")
        #expect(WordTypeLabel.display("существительное") == "существительное")
    }
}

@MainActor
struct VoiceLanguageTests {
    @Test func cardsKeepTheirOwnVoiceLanguage() {
        #expect(AudioManager.clipLanguage("Français") == "Français")
        #expect(AudioManager.clipLanguage(nil) == AudioManager.savedLanguage())
        #expect(AudioManager.clipLanguage("") == AudioManager.savedLanguage())

        let manager = AudioManager.shared
        let text = "droword-test-\(UUID().uuidString.lowercased())"
        TTSCache.shared.store(data: Data([1]), for: text, voice: manager.voice(for: "Français"), language: "Français")
        #expect(manager.hasCachedAudio(for: text, language: "Français"))
        #expect(!manager.hasCachedAudio(for: text, language: "Español"))
    }
}

@MainActor
struct ActiveDayAndPathTests {
    @Test func activeDayIsStudiedOrAdded() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else {
            Issue.record("No yesterday")
            return
        }
        let words = [TestWords.make("la plage", dateAdded: yesterday.addingTimeInterval(3600))]
        let added = WeekProgress.addedDays(words, calendar: calendar)

        #expect(WeekProgress.isActive(yesterday, studied: false, addedDays: added, calendar: calendar))
        #expect(WeekProgress.isActive(today, studied: true, addedDays: added, calendar: calendar))
        #expect(!WeekProgress.isActive(today, studied: false, addedDays: added, calendar: calendar))
    }

    @Test func pathShowsWithoutWords() {
        #expect(LearningPathStore.showsOnHome(hasPath: false, online: true))
        #expect(LearningPathStore.showsOnHome(hasPath: true, online: false))
        #expect(!LearningPathStore.showsOnHome(hasPath: false, online: false))
    }
}
