import Foundation
import Testing
@testable import Droword

@MainActor
struct HomeListsTests {
    @Test func lessonSubtitleSplitsNewAndReview() {
        #expect(DailyLessonBuilder.lessonSubtitle(newCount: 0, reviewCount: 0).isEmpty)
        #expect(DailyLessonBuilder.lessonSubtitle(newCount: 0, reviewCount: 8) == String(localized: "\(8) words to review"))
        #expect(DailyLessonBuilder.lessonSubtitle(newCount: 4, reviewCount: 0) == String(localized: "\(4) new words"))
        let mixed = DailyLessonBuilder.lessonSubtitle(newCount: 3, reviewCount: 5)
        #expect(mixed.contains("3"))
        #expect(mixed.contains("5"))
        #expect(!mixed.contains(String(localized: "Mixed")))
    }

    @Test func suggestionsBelongToTheirLanguage() {
        let store = SuggestedWordsStore()
        let saved = (store.suggestedWords, store.topic, store.language)
        defer {
            store.language = saved.2
            store.topic = saved.1
            store.suggestedWords = saved.0
        }

        store.language = "Español"
        store.suggestedWords = (0..<5).map { SuggestedWord(word: "palabra\($0)", translation: "слово \($0)") }

        #expect(store.words(for: "Español").count == SuggestedWordsStore.visibleLimit)
        #expect(store.words(for: "Français").isEmpty)
        #expect(!store.hasContent(for: "Français"))
        #expect(store.hasContent(for: "Español"))

        store.language = nil
        #expect(store.words(for: "Español").isEmpty)
    }

    @Test func packWordsMatchWithoutArticlesAndPerLanguage() {
        #expect(WordPackProgress.key("La pomme") == "pomme")
        #expect(WordPackProgress.key("L'eau") == "eau")
        #expect(WordPackProgress.key("Der Bahnhof") == "bahnhof")
        #expect(WordPackProgress.key("Будь ласка") == "будь ласка")

        let words = [
            TestWords.make("Pomme", language: "Français"),
            TestWords.make("No", language: "English")
        ]
        let french = WordPackProgress.dictionaryKeys(words, language: "Français")
        #expect(french.contains("pomme"))
        #expect(!french.contains("no"))
        let pack = StarterWord(word: "La pomme", translation: "Яблоко", type: "noun", transcription: nil)
        #expect(WordPackProgress.isSaved(pack, in: french))
    }

    @Test func builtInPacksDropTemplateExamplesOutsideEnglish() {
        let french = WordPacksData.builtIn(packID: "food", learning: "Français", native: "Русский") ?? []
        #expect(!french.isEmpty)
        #expect(french.allSatisfy { $0.example == nil && $0.collocations.isEmpty })
        let english = WordPacksData.builtIn(packID: "food", learning: "English", native: "Русский") ?? []
        #expect(english.contains { !($0.example ?? "").isEmpty })
    }

    @Test func unknownPairsStillOfferPacksOnline() {
        #expect(WordPackProgress.remainingCount(packID: "food", learning: "Suomi", native: "Deutsch", saved: [], online: true) == WordPackProgress.expectedSize)
        #expect(WordPackProgress.remainingCount(packID: "verbs", learning: "Suomi", native: "Deutsch", saved: [], online: true) == 10)
        #expect(WordPackProgress.remainingCount(packID: "verbs", learning: "Suomi", native: "Deutsch", saved: [], online: false) == nil)
        #expect(WordPacksData.tagName(for: "verbs") == "Verbs")
        #expect(WordPackProgress.remainingCount(packID: "food", learning: "Suomi", native: "Deutsch", saved: [], online: false) == nil)
    }
}
