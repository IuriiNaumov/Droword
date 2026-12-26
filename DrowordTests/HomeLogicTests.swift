import Foundation
import Testing
@testable import Droword

@MainActor
struct StoryPickerTests {
    @Test func picksDueWordsFirstAndSkipsUnusableOnes() {
        let now = Date()
        let due = TestWords.make("le pain", introduced: true, dueDate: now.addingTimeInterval(-3600))
        let fresh = TestWords.make("le lait", dateAdded: now)
        let old = TestWords.make("le sel", dateAdded: now.addingTimeInterval(-86_400 * 3))
        let untranslated = TestWords.make("le sucre", translation: "")
        let phrase = TestWords.make("une très longue expression ici")
        let spanish = TestWords.make("el queso", language: "Español")

        let seeds = StoryWordPicker.candidates(
            from: [old, untranslated, phrase, spanish, fresh, due],
            learningLanguage: TestWords.language,
            preferredTags: []
        )
        #expect(seeds.map(\.word) == ["le pain", "le lait", "le sel"])
    }

    @Test func aTopicWithThreeWordsBecomesTheTheme() {
        var food = (0..<3).map { TestWords.make("food\($0)") }
        for index in food.indices { food[index].tag = "Food" }
        let other = (0..<4).map { TestWords.make("other\($0)") }
        let seeds = StoryWordPicker.candidates(from: other + food, learningLanguage: TestWords.language, preferredTags: ["food"])
        #expect(Set(seeds.map(\.word)) == ["food0", "food1", "food2"])
    }

    @Test func theSameWordIsOfferedOnce() {
        let words = [TestWords.make("le chat"), TestWords.make("Le chat"), TestWords.make("le chien")]
        let seeds = StoryWordPicker.candidates(from: words, learningLanguage: TestWords.language, preferredTags: [])
        #expect(seeds.count == 2)
    }

    @Test func respectsTheLimit() {
        let words = (0..<9).map { TestWords.make("mot\($0)") }
        #expect(StoryWordPicker.candidates(from: words, learningLanguage: TestWords.language, preferredTags: []).count == 5)
        #expect(StoryWordPicker.candidates(from: [], learningLanguage: TestWords.language, preferredTags: []).isEmpty)
    }
}

@MainActor
struct WeeklyRecapTests {
    private let calendar = Calendar.current

    @Test func showsOnlyOnTheLastDayOfTheWeekAndOnce() throws {
        let now = Date()
        let days = WeekProgress.weekDays(containing: now)
        let last = try #require(days.last).addingTimeInterval(12 * 3600)
        let first = try #require(days.first).addingTimeInterval(12 * 3600)
        #expect(WeeklyRecap.isDue(seenWeek: "", now: last))
        #expect(!WeeklyRecap.isDue(seenWeek: "", now: first))
        #expect(!WeeklyRecap.isDue(seenWeek: WeekProgress.weekKey(for: last), now: last))
    }

    @Test func countsThisWeeksWordsAndTheToughestOne() throws {
        let language = "Testish"
        let now = Date()
        let weekStart = try #require(WeekProgress.weekDays(containing: now).first)
        let tough = TestWords.make("difficile", language: language, introduced: true, lapses: 4, dateAdded: weekStart.addingTimeInterval(-86_400 * 10))
        let mild = TestWords.make("facile", language: language, introduced: true, lapses: 1, dateAdded: now)
        let other = TestWords.make("otro", language: "Español", introduced: true, lapses: 9, dateAdded: now)
        let recap = WeeklyRecap.make(words: [tough, mild, other], language: language, now: now)
        #expect(recap.wordsAdded == 1)
        #expect(recap.hardestWord == "difficile")
    }
}

@MainActor
struct SoftCoverQueueTests {
    @Test func coversComeOutByPriorityOneAtATime() {
        var queue: [HomeSoftCover] = []
        HomeSoftCover.enqueue(.proInvite, into: &queue, presented: nil)
        HomeSoftCover.enqueue(.studyExtras, into: &queue, presented: nil)
        HomeSoftCover.enqueue(.firstWords, into: &queue, presented: nil)
        #expect(queue == [.firstWords, .studyExtras, .proInvite])

        #expect(HomeSoftCover.next(from: &queue, presented: .coachMarks, blocked: false) == nil)
        #expect(HomeSoftCover.next(from: &queue, presented: nil, blocked: true) == nil)
        #expect(HomeSoftCover.next(from: &queue, presented: nil, blocked: false) == .firstWords)
        #expect(queue == [.studyExtras, .proInvite])
    }

    @Test func aCoverIsNeverQueuedTwice() {
        var queue: [HomeSoftCover] = [.weeklyRecap]
        HomeSoftCover.enqueue(.weeklyRecap, into: &queue, presented: nil)
        HomeSoftCover.enqueue(.reminderInvite, into: &queue, presented: .reminderInvite)
        #expect(queue == [.weeklyRecap])
    }

    @Test func sameRankKeepsArrivalOrder() {
        var queue: [HomeSoftCover] = []
        HomeSoftCover.enqueue(.weeklyRecap, into: &queue, presented: nil)
        HomeSoftCover.enqueue(.reminderInvite, into: &queue, presented: nil)
        HomeSoftCover.enqueue(.reminderTime, into: &queue, presented: nil)
        #expect(queue == [.weeklyRecap, .reminderInvite, .reminderTime])
    }

    @Test func reviewIsAskedOnceAtTenWords() {
        #expect(!ReviewPrompt.isDue(wordCount: 9, hasRequested: false))
        #expect(ReviewPrompt.isDue(wordCount: 10, hasRequested: false))
        #expect(!ReviewPrompt.isDue(wordCount: 40, hasRequested: true))
    }
}

@MainActor
struct DailyChallengeTests {
    private final class Clock {
        var day = "2026-05-10"
    }

    @Test func everyDayHasTheWordGoalAndTwoOthers() {
        let manager = DailyChallengeManager(defaults: TestWords.isolatedDefaults(), today: { "2026-05-10" })
        #expect(manager.challenges.count == 3)
        #expect(manager.challenges.first?.type == .addWords)
        #expect(Set(manager.challenges.map(\.type)).count == 3)
    }

    @Test func progressCompletesAndCountsOnce() throws {
        let defaults = TestWords.isolatedDefaults()
        let manager = DailyChallengeManager(defaults: defaults, today: { "2026-05-10" })
        let goal = try #require(manager.dailyGoalChallenge)
        manager.recordWordsAdded(count: goal.targetValue)
        #expect(manager.dailyGoalChallenge?.isCompleted == true)
        #expect(manager.totalCompleted == 1)
        manager.recordWordsAdded(count: 5)
        #expect(manager.totalCompleted == 1)

        let reopened = DailyChallengeManager(defaults: defaults, today: { "2026-05-10" })
        #expect(reopened.dailyGoalChallenge?.currentValue == goal.targetValue)
        #expect(reopened.totalCompleted == 1)
    }

    @Test func aPerfectQuizCountsAsAQuizToo() {
        let manager = DailyChallengeManager(defaults: TestWords.isolatedDefaults(), today: { "2026-05-10" })
        let before = manager.challenges
        manager.recordQuizCompleted(score: 5, total: 5)
        for (old, new) in zip(before, manager.challenges) {
            switch new.type {
            case .perfectQuiz, .practiceQuiz: #expect(new.currentValue == old.currentValue + 1)
            default: #expect(new.currentValue == old.currentValue)
            }
        }
        manager.recordQuizCompleted(score: 0, total: 0)
    }

    @Test func progressAfterMidnightGoesToTheNewDay() throws {
        let clock = Clock()
        let manager = DailyChallengeManager(defaults: TestWords.isolatedDefaults(), today: { clock.day })
        let yesterday = try #require(manager.dailyGoalChallenge)
        clock.day = "2026-05-11"
        manager.recordWordsAdded(count: 1)
        let today = try #require(manager.dailyGoalChallenge)
        #expect(today.date == "2026-05-11")
        #expect(today.id != yesterday.id)
        #expect(today.currentValue == 1)
    }

    @Test func dismissingNeedsEverythingDone() {
        let manager = DailyChallengeManager(defaults: TestWords.isolatedDefaults(), today: { "2026-05-10" })
        manager.dismissCompletedForToday()
        #expect(manager.showsOnHome)
    }
}
