import Foundation
import Testing
@testable import Droword

@MainActor
struct DailyLessonBuilderTests {
    let now = TestWords.date("2026-12-24 10:00")

    private func pick(_ words: [StoredWord]) -> [StoredWord] {
        DailyLessonBuilder.pickWords(
            from: words,
            profile: LearningProfileStore.shared,
            learningLanguage: TestWords.language,
            now: now
        )
    }

    @Test func neverMoreThanMaxWords() {
        let words = (0..<20).map {
            TestWords.make("w\($0)", introduced: true, repetitions: 1, intervalDays: 1, dueDate: now.addingTimeInterval(-3600))
        }
        #expect(pick(words).count == DailyLessonBuilder.maxWords)
    }

    @Test func skipsOtherLanguagesMissingTranslationsAndLongPhrases() {
        let due = now.addingTimeInterval(-3600)
        let words = [
            TestWords.make("ok", introduced: true, dueDate: due),
            TestWords.make("other", language: "Elsewhere", introduced: true, dueDate: due),
            TestWords.make("blank", translation: "", introduced: true, dueDate: due),
            TestWords.make("none", translation: nil, introduced: true, dueDate: due),
            TestWords.make("this is far too long", introduced: true, dueDate: due)
        ]
        #expect(pick(words).map(\.word) == ["ok"])
    }

    @Test func dueWordsComeBeforeTheRest() {
        let later = now.addingTimeInterval(5 * 86400)
        var words = (0..<6).map {
            TestWords.make("calm\($0)", introduced: true, repetitions: 4, intervalDays: 30, dueDate: later)
        }
        words += (0..<3).map {
            TestWords.make("due\($0)", introduced: true, repetitions: 2, intervalDays: 6, dueDate: now.addingTimeInterval(-60))
        }
        let picked = pick(words)
        #expect(Array(picked.prefix(3)).allSatisfy { $0.word.hasPrefix("due") })
    }

    @Test func quickRoundNeedsAFullLesson() {
        let base = DailyLessonPlan(
            title: "", subtitle: "", words: [], minutes: 5, styleLabel: "", topicLabels: [],
            canStart: true, isDone: false, correct: 0, total: 0, tomorrowWords: [],
            nextReviewCount: 0, nextReviewDate: nil
        )
        let five = DailyLessonPlan(
            title: "", subtitle: "", words: (0..<5).map { TestWords.make("a\($0)") }, minutes: 4,
            styleLabel: "", topicLabels: [], canStart: true, isDone: false, correct: 0, total: 0,
            tomorrowWords: [], nextReviewCount: 0, nextReviewDate: nil
        )
        let eight = DailyLessonPlan(
            title: "", subtitle: "", words: (0..<8).map { TestWords.make("b\($0)") }, minutes: 5,
            styleLabel: "", topicLabels: [], canStart: true, isDone: false, correct: 0, total: 0,
            tomorrowWords: [], nextReviewCount: 0, nextReviewDate: nil
        )
        #expect(!base.canGoQuick)
        #expect(!five.canGoQuick)
        #expect(eight.canGoQuick)
        #expect(eight.quick().words.count == DailyLessonPlan.quickWords)
        #expect(eight.quick().isQuick)
    }
}
