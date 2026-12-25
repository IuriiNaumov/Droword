import Foundation
import Testing
@testable import Droword

@MainActor
struct MasteryAndGoalsTests {
    @Test func stages() {
        #expect(WordMastery.stage(of: TestWords.make("a")) == .new)
        #expect(WordMastery.stage(of: TestWords.make("b", introduced: true, repetitions: 1, intervalDays: 1)) == .learning)
        #expect(WordMastery.stage(of: TestWords.make("c", introduced: true, repetitions: 2, intervalDays: 6)) == .known)
        #expect(WordMastery.stage(of: TestWords.make("d", introduced: true, repetitions: 4, intervalDays: 21)) == .mastered)
    }

    @Test func leechNeedsLapsesAndNotKnown() {
        #expect(WordMastery.isLeech(TestWords.make("a", introduced: true, lapses: 3)))
        #expect(!WordMastery.isLeech(TestWords.make("b", introduced: true, lapses: 2)))
        #expect(!WordMastery.isLeech(TestWords.make("c", introduced: true, repetitions: 3, intervalDays: 10, lapses: 5)))
    }

    @Test func knownCountFiltersLanguage() {
        let words = [
            TestWords.make("a", introduced: true, repetitions: 2, intervalDays: 6),
            TestWords.make("b", introduced: true, repetitions: 2, intervalDays: 30),
            TestWords.make("c", language: "Other", introduced: true, repetitions: 2, intervalDays: 30),
            TestWords.make("d", introduced: true, repetitions: 1, intervalDays: 1)
        ]
        #expect(WordMastery.knownCount(in: words, language: TestWords.language) == 2)
    }

    @Test func slippingMeansOverdueByADay() {
        let now = TestWords.date("2026-12-24 10:00")
        let words = [
            TestWords.make("a", introduced: true, dueDate: now.addingTimeInterval(-2 * 86400)),
            TestWords.make("b", introduced: true, dueDate: now.addingTimeInterval(-3600)),
            TestWords.make("c", introduced: false, dueDate: now.addingTimeInterval(-5 * 86400))
        ]
        #expect(WordMastery.slippingCount(in: words, language: TestWords.language, now: now) == 1)
    }

    @Test func levelLadder() {
        #expect(LevelGoal.next(after: 0) == LevelGoal.Step(level: "A1", target: 250, previous: 0))
        #expect(LevelGoal.next(after: 250)?.level == "A2")
        #expect(LevelGoal.next(after: 999)?.level == "B1")
        #expect(LevelGoal.next(after: 8000) == nil)
        #expect(LevelGoal.next(after: 0, above: "A1")?.level == "A2")
        #expect(LevelGoal.next(after: 600, above: "A1")?.level == "B1")
        #expect(LevelGoal.next(after: 0, above: "C2") == nil)
        let step = LevelGoal.Step(level: "B1", target: 1000, previous: 500)
        #expect(step.progress(known: 750) == 0.5)
        #expect(step.progress(known: 100) == 0)
        #expect(step.progress(known: 5000) == 1)
    }

    @Test func analyticsBuckets() {
        #expect(Analytics.bucket(0) == "0")
        #expect(Analytics.bucket(3) == "1-4")
        #expect(Analytics.bucket(19) == "5-19")
        #expect(Analytics.bucket(120) == "50-199")
        #expect(Analytics.bucket(5000) == "200+")
    }
}
