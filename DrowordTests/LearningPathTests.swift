import Foundation
import Testing
@testable import Droword

@MainActor
struct LearningPathTests {
    private func store() -> LearningPathStore {
        let store = LearningPathStore(defaults: TestWords.isolatedDefaults())
        store.use(language: TestWords.language)
        store.replacePath([
            PathStep(id: "greetings", kind: .phrases, title: "Bonjour", goal: ""),
            PathStep(id: "articles", kind: .grammar, title: "Articles", goal: ""),
            PathStep(id: "cafe", kind: .listening, title: "Au café", goal: "")
        ], level: "A1")
        return store
    }

    @Test func walksStepsInOrderOncePerDay() {
        let path = store()
        let today = TestWords.date("2026-12-24 10:00")
        #expect(path.nextStep?.id == "greetings")
        #expect(path.canStartNewStep(isPremium: false, now: today))

        path.markDone(path.nextStep!, now: today)
        #expect(path.nextStep?.id == "articles")
        #expect(path.doneCount == 1)
        #expect(path.stepNumber == 2)
        #expect(!path.canStartNewStep(isPremium: false, now: today))
        #expect(path.canStartNewStep(isPremium: true, now: today))
        #expect(path.canStartNewStep(isPremium: false, now: today.addingTimeInterval(24 * 3600)))
        #expect(path.upcoming.map(\.id) == ["cafe"])
    }

    @Test func needsANewPathWhenLevelChangesOrAllDone() {
        let path = store()
        #expect(!path.needsPath(level: "A1"))
        #expect(path.needsPath(level: "A2"))
        for step in path.state.steps { path.markDone(step) }
        #expect(path.nextStep == nil)
        #expect(path.needsPath(level: "A1"))
        #expect(path.state.finishedTitles == ["Bonjour", "Articles", "Au café"])
    }

    @Test func mistakesGroupIntoWeakTopicsAndClearAfterAFixDrill() {
        let path = store()
        let now = TestWords.date("2026-12-24 12:00")
        path.log([.init(label: "articles", fix: "le maison → la maison"), .init(label: "Word order", fix: "")], now: now)
        path.log([.init(label: "Articles", fix: "un pomme → une pomme")], now: now)

        let topics = path.weakTopics(now: now)
        #expect(topics.first?.label == "Articles")
        #expect(topics.first?.count == 2)
        #expect(topics.first?.fixes.count == 2)

        let fix = path.fixStep(for: topics[0])
        #expect(fix.id.hasPrefix(LearningPathStore.fixPrefix))
        path.markDone(fix, now: now)
        #expect(path.weakTopics(now: now).map(\.label) == ["Word order"])
        #expect(path.nextStep?.id == "greetings")
        #expect(!path.stepDoneToday(now: now))
    }

    @Test func oldMistakesFadeAfterAMonth() {
        let path = store()
        let then = TestWords.date("2026-11-01 12:00")
        path.log([.init(label: "Articles", fix: "")], now: then)
        #expect(path.weakTopics(now: then).count == 1)
        #expect(path.weakTopics(now: then.addingTimeInterval(31 * 24 * 3600)).isEmpty)
    }

    @Test func levelCheckIsMonthlyAndNeedsWords() {
        let path = store()
        let now = TestWords.date("2026-12-24 12:00")
        #expect(!path.levelCheckDue(wordCount: 5, now: now))
        #expect(path.levelCheckDue(wordCount: 20, now: now))
        path.record(LevelResult(date: now, level: "A2", correct: 5, total: 12))
        #expect(!path.levelCheckDue(wordCount: 20, now: now.addingTimeInterval(10 * 24 * 3600)))
        #expect(path.levelCheckDue(wordCount: 20, now: now.addingTimeInterval(31 * 24 * 3600)))
    }

    @Test func levelEstimate() {
        func answers(_ pairs: [(String, Int)]) -> [(level: String, correct: Bool)] {
            pairs.flatMap { level, right in
                (0..<2).map { (level: level, correct: $0 < right) }
            }
        }
        #expect(LearningPathStore.estimateLevel(answers([("A1", 0), ("A2", 0)])) == "A1")
        #expect(LearningPathStore.estimateLevel(answers([("A1", 2), ("A2", 0), ("B1", 2)])) == "A1")
        #expect(LearningPathStore.estimateLevel(answers([("A1", 2), ("A2", 2), ("B1", 1), ("B2", 2)])) == "B1")
        #expect(LearningPathStore.estimateLevel(answers([("A1", 2), ("A2", 2), ("B1", 2), ("B2", 2), ("C1", 2), ("C2", 2)])) == "C2")
    }

    @Test func pathIsSavedPerLanguage() {
        let defaults = TestWords.isolatedDefaults()
        let first = LearningPathStore(defaults: defaults)
        first.use(language: "Français")
        first.replacePath([PathStep(id: "a", kind: .grammar, title: "A", goal: "")], level: "A1")
        first.markDone(first.nextStep!)

        let second = LearningPathStore(defaults: defaults)
        second.use(language: "Français")
        #expect(second.doneCount == 1)
        second.use(language: "Deutsch")
        #expect(!second.hasPath)
    }

    @Test func generatedFixIdsDoNotBlockThePath() {
        let path = store()
        path.replacePath([PathStep(id: "fix-word-order", kind: .grammar, title: "Word order", goal: "")], level: "A1")
        let step = path.nextStep!
        #expect(!step.id.hasPrefix(LearningPathStore.fixPrefix))
        path.markDone(step)
        #expect(path.nextStep == nil)
    }

    @Test func mistakesMadeDuringAFixDrillStay() {
        let path = store()
        let before = TestWords.date("2026-12-24 09:00")
        let start = TestWords.date("2026-12-24 10:00")
        let during = TestWords.date("2026-12-24 10:01")
        path.log([.init(label: "Articles", fix: "")], now: before)
        let fix = path.fixStep(for: path.weakTopics(now: start)[0])
        path.log([.init(label: "Articles", fix: "le plage → la plage")], now: during)
        path.markDone(fix, startedAt: start, now: during)
        #expect(path.weakTopics(now: during).first?.count == 1)
    }

    @Test func orderChipsWorkWithoutSpaces() {
        #expect(PathStepView.tokens("Je suis étudiant.") == ["Je", "suis", "étudiant."])
        let japanese = PathStepView.tokens("私は学生です")
        #expect(japanese.count > 1)
        #expect(japanese.joined() == "私は学生です")
    }
}
