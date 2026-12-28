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

    @Test func alphabetChartsHaveEveryLetterInOrder() {
        func count(_ language: String) -> Int {
            (AlphabetChart.sections(for: language) ?? []).flatMap(\.letters).compactMap { $0 }.count
        }
        #expect(count("Русский") == 33)
        #expect(count("Українська") == 33)
        #expect(count("Ελληνικά") == 24)
        #expect(count("日本語") == 46)
        #expect(count("한국어") == 31)
        #expect(count("العربية") == 28)
        #expect(count("עברית") == 22)
        #expect(count("हिन्दी") == 43)
        #expect(count("ไทย") == 44)
        #expect(AlphabetChart.sections(for: "中文") == nil)
        #expect(AlphabetChart.sections(for: "Français") == nil)
        let russian = AlphabetChart.sections(for: "Русский")?.first?.letters.compactMap { $0 } ?? []
        #expect(russian.first?.glyph == "А а")
        #expect(russian.last?.glyph == "Я я")
        #expect(russian.map(\.latin).allSatisfy { !$0.isEmpty })
    }

    @Test func oldAlphabetPathsRebuildOnce() {
        let path = store()
        #expect(!path.hasOldAlphabetSteps)
        path.replacePath([PathStep(id: "cyrillic", kind: .grammar, title: "Cyrillic letters А–Л", goal: "")], level: "A1")
        #expect(path.hasOldAlphabetSteps)
        #expect(path.needsPath(level: "A1"))

        path.replacePath([PathStep(id: "script-2", kind: .grammar, title: "Буквы: В Е Н", goal: "")], level: "A1")
        #expect(path.hasOldAlphabetSteps)

        path.replacePath([PathStep(id: "greetings", kind: .phrases, title: "Привет", goal: "")], level: "A1")
        #expect(!path.hasOldAlphabetSteps)
        #expect(!path.needsPath(level: "A1"))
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
        path.markDone(path.state.steps[0])
        #expect(!path.needsPath(level: "A2"))
        for step in path.state.steps { path.markDone(step) }
        #expect(path.nextStep == nil)
        #expect(path.isFinished)
        #expect(!path.needsPath(level: "A1"))
        #expect(path.needsPath(level: "A2"))
        #expect(path.state.finishedTitles == ["Bonjour", "Articles", "Au café"])

        path.startNextPath()
        #expect(path.needsPath(level: "A1"))
    }

    @Test func finishingAPathCountsAndGivesAFreeLevelCheck() {
        let path = store()
        #expect(!path.levelCheckDue(wordCount: 0))
        for step in path.state.steps { path.markDone(step) }
        #expect(path.pathsDone == 1)
        #expect(path.hasFreeCheck)
        #expect(path.levelCheckDue(wordCount: 0))
        #expect(path.needsFinishCelebration)
        path.markFinishCelebrated()
        #expect(!path.needsFinishCelebration)

        path.record(LevelResult(date: Date(), level: "A2", correct: 8, total: 12))
        #expect(!path.hasFreeCheck)
        #expect(!path.levelCheckDue(wordCount: 40))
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

    private func bank() -> [LevelCheckQuestion] {
        LevelCheckPlan.levels.flatMap { level in
            (0..<3).map { LevelCheckQuestion(level: level, prompt: "\(level)-\($0)", options: ["ok", "no"], answer: "ok") }
        }
    }

    private func run(from start: String, knows known: Set<String>) -> LevelCheckPlan {
        var plan = LevelCheckPlan(questions: bank(), startLevel: start)
        while let question = plan.current {
            plan.answer(known.contains(question.level) ? "ok" : "")
        }
        return plan
    }

    @Test func levelCheckStartsAtTheCurrentLevel() {
        let plan = LevelCheckPlan(questions: bank(), startLevel: "B1")
        #expect(plan.current?.level == "B1")
        #expect(plan.total == 3)
    }

    @Test func levelCheckClimbsUntilAFailedBlock() {
        let plan = run(from: "A2", knows: ["A1", "A2", "B1"])
        #expect(plan.estimate == "B1")
        #expect(plan.answers.count == 9)
        #expect(plan.isFinished)
    }

    @Test func levelCheckStepsDownAfterAFailedBlock() {
        let plan = run(from: "B2", knows: ["A1", "A2"])
        #expect(plan.estimate == "A2")
        #expect(plan.answers.count == 9)
    }

    @Test func levelCheckBottomAndTop() {
        #expect(run(from: "A1", knows: []).estimate == "A1")
        #expect(run(from: "A1", knows: []).answers.count == 3)
        #expect(run(from: "C1", knows: Set(LevelCheckPlan.levels)).estimate == "C2")
    }

    @Test func levelCheckTwoOfThreePassesAndDontKnowIsWrong() {
        var plan = LevelCheckPlan(questions: bank(), startLevel: "B1")
        plan.answer("ok")
        plan.answer("")
        plan.answer("ok")
        #expect(plan.current?.level == "B2")
        plan.answer("ok")
        plan.answer("")
        plan.answer("")
        #expect(plan.isFinished)
        #expect(plan.estimate == "B1")
        #expect(plan.correctCount == 3)
    }

    @Test func levelCheckWithoutQuestionsIsFinished() {
        #expect(LevelCheckPlan(questions: [], startLevel: "B1").isFinished)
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

    @Test func aNewNativeLanguageNeedsANewPath() {
        let path = store()
        path.replacePath(path.state.steps, level: "A1", native: "Русский")
        path.seed(StepContent(explanation: "", examples: [], dialog: [], exercises: [], words: [], question: "", questionHint: ""), for: path.state.steps[0])
        #expect(!path.needsPath(level: "A1", native: "Русский"))
        #expect(path.needsPath(level: "A1", native: "English"))
        path.replacePath(path.state.steps, level: "A1", native: "English")
        #expect(path.state.contents.isEmpty)
        #expect(path.state.native == "English")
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

@MainActor
struct PathReminderTests {
    private func state(doneToday: Bool, now: Date) -> LearningPathState {
        var state = LearningPathState()
        state.steps = [
            PathStep(id: "a", kind: .phrases, title: "Bonjour", goal: ""),
            PathStep(id: "b", kind: .grammar, title: "Passé composé", goal: "")
        ]
        state.done = ["a": now]
        state.lastStepDay = doneToday ? LearningPathStore.dayKey(now) : "2000-01-01"
        return state
    }

    @Test func remindsAboutTheRealNextStep() {
        let now = TestWords.date("2026-12-24 09:00")
        let open = state(doneToday: false, now: now)
        #expect(open.reminder(dayOffset: 0, now: now) == PathReminder(number: 2, title: "Passé composé"))
        #expect(open.reminder(dayOffset: 3, now: now)?.number == 2)

        let doneToday = state(doneToday: true, now: now)
        #expect(doneToday.reminder(dayOffset: 0, now: now) == nil)
        #expect(doneToday.reminder(dayOffset: 1, now: now)?.title == "Passé composé")
    }

    @Test func weakTopicNeedsTwoMistakes() {
        let now = TestWords.date("2026-12-24 09:00")
        var state = LearningPathState()
        state.mistakes = [MistakeEntry(label: "Articles", fix: "", date: now)]
        #expect(state.topWeakLabel(now: now) == nil)
        state.mistakes.append(MistakeEntry(label: "Articles", fix: "", date: now))
        #expect(state.topWeakLabel(now: now) == "Articles")
    }

    @Test func dailyCopyUsesThePath() {
        let path = NotificationCopy.PathInfo(number: 4, title: "Passé composé")
        let message = NotificationCopy.daily(dueCount: 3, word: nil, hour: 9, day: 0, path: path)
        #expect(message.opensPath)
        #expect((message.title + message.body).contains("Passé composé"))
        #expect((message.title + message.body).contains("4"))
        let quizDay = NotificationCopy.daily(
            dueCount: 3,
            word: .init(text: "la plage", meaning: "пляж"),
            hour: 9,
            day: 2,
            path: path
        )
        #expect(!quizDay.opensPath)
    }

    @Test func oldAlphabetStepsAreRecognized() {
        #expect(PathStep(id: "b", kind: .grammar, title: "Cyrillic letters А–Л and sounds", goal: "").teachesScript)
        #expect(PathStep(id: "c", kind: .grammar, title: "Хирагана: あ、い、う", goal: "").teachesScript)
        #expect(!PathStep(id: "d", kind: .grammar, title: "Артикли le, la, les", goal: "").teachesScript)
        #expect(!PathStep(id: "e", kind: .phrases, title: "Write a letter", goal: "").teachesScript)
        #expect(PathStep(id: "f", kind: .grammar, title: "x", goal: "") == (try? JSONDecoder().decode(PathStep.self, from: Data(#"{"id":"f","kind":"script","title":"x"}"#.utf8))))
    }
}
