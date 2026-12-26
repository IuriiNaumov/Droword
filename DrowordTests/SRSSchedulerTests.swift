import Foundation
import Testing
@testable import Droword

@MainActor
struct SRSSchedulerTests {
    let now = TestWords.date("2026-12-24 10:00")
    let fresh = SchedulingState(easeFactor: 2.5, intervalDays: 0, repetitions: 0, lapses: 0)

    @Test func hardReviewComesBackInTenMinutes() {
        let result = SRSScheduler.scheduleReview(state: fresh, grade: .hard, now: now)
        #expect(result.dueDate == now.addingTimeInterval(10 * 60))
        #expect(result.reinsertAfterCards == 2)
        #expect(result.state.repetitions == 0)
    }

    @Test func goodReviewLadder() {
        let first = SRSScheduler.scheduleReview(state: fresh, grade: .good, now: now)
        #expect(first.state.intervalDays == 1)
        let second = SRSScheduler.scheduleReview(state: first.state, grade: .good, now: now)
        #expect(second.state.intervalDays == 6)
        let third = SRSScheduler.scheduleReview(state: second.state, grade: .good, now: now)
        #expect(third.state.intervalDays > 6)
    }

    @Test func easyReviewJumpsFurther() {
        let good = SRSScheduler.scheduleReview(state: fresh, grade: .good, now: now)
        let easy = SRSScheduler.scheduleReview(state: fresh, grade: .easy, now: now)
        #expect(easy.state.intervalDays > good.state.intervalDays)
    }

    @Test func previewMatchesSchedule() {
        let state = SchedulingState(easeFactor: 2.3, intervalDays: 6, repetitions: 2, lapses: 0)
        for grade in [SRSScheduler.ReviewGrade.good, .easy] {
            let preview = SRSScheduler.previewReviewIntervalDays(state: state, grade: grade)
            let real = SRSScheduler.scheduleReview(state: state, grade: grade, now: now).state.intervalDays
            #expect(preview == real)
        }
    }

    @Test func wrongQuizAnswerIsALapse() {
        let known = SchedulingState(easeFactor: 2.5, intervalDays: 12, repetitions: 3, lapses: 0)
        let result = SRSScheduler.scheduleQuiz(state: known, correct: false, now: now)
        #expect(result.state.lapses == 1)
        #expect(result.state.repetitions == 0)
        #expect(result.state.intervalDays == 0)
        #expect(result.dueDate == now.addingTimeInterval(10 * 60))
    }

    @Test func firstCorrectQuizReturnsSameDay() {
        let result = SRSScheduler.scheduleQuiz(state: fresh, correct: true, now: now)
        #expect(result.dueDate == now.addingTimeInterval(8 * 3600))
        let strong = SRSScheduler.scheduleQuiz(state: fresh, correct: true, strong: true, now: now)
        #expect(strong.state.intervalDays == 1)
    }

    @Test func almostCorrectStillCounts() {
        let result = SRSScheduler.scheduleQuiz(state: fresh, correct: true, almostCorrect: true, now: now)
        #expect(result.state.repetitions == 1)
        #expect(result.state.lapses == 0)
    }

    @Test func easeFactorStaysInBounds() {
        var ef = 2.5
        for _ in 0..<50 { ef = SRSScheduler.updatedEaseFactor(current: ef, q: 0) }
        #expect(ef == 1.3)
        for _ in 0..<50 { ef = SRSScheduler.updatedEaseFactor(current: ef, q: 5) }
        #expect(ef == 3.0)
    }

    @Test func dueOnlyWhenIntroduced() {
        let past = now.addingTimeInterval(-60)
        #expect(WordDue.isDue(introduced: true, dueDate: past, now: now))
        #expect(!WordDue.isDue(introduced: false, dueDate: past, now: now))
        #expect(!WordDue.isDue(introduced: true, dueDate: now.addingTimeInterval(60), now: now))
    }
}
