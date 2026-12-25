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
}
