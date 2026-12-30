import Foundation
import Testing
import UIKit
@testable import Droword

@MainActor
@Suite(.serialized)
struct QuizSessionTests {
    private static let keys = [
        "dailyLimits.date", "dailyLimits.tts", "dailyLimits.ttsHeard",
        AppStorageKeys.isPremium, AppStorageKeys.practiceRotationCursor, "savedQuizSession"
    ]

    private func withCleanState(_ body: () -> Void) {
        let defaults = UserDefaults.standard
        let saved = Self.keys.map { ($0, defaults.object(forKey: $0)) }
        defer {
            for (key, value) in saved {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        Self.keys.forEach { defaults.removeObject(forKey: $0) }
        body()
    }

    private func words(_ count: Int, repetitions: Int = 3) -> [StoredWord] {
        (0..<count).map { index in
            TestWords.make("mot\(index)", translation: "слово\(index)", introduced: true, repetitions: repetitions, intervalDays: 2)
        }
    }

    private func spendAllFreeVoice() {
        for index in 0..<DailyLimitsManager.maxFreeTTS {
            DailyLimitsManager.recordTTS(for: "spent-\(index)")
        }
    }

    @Test func lessonKeepsOrderAndStartsWithAnEasyQuestion() {
        withCleanState {
            let session = QuizSessionManager()
            let plan = words(6)
            session.prepareLessonSession(from: plan)
            #expect(session.queue.map(\.id) == plan.map(\.id))
            #expect(session.exerciseTypes[plan[0].id] == .multipleChoice)
            #expect(session.originalTotal == 6)
        }
    }

    @Test func newWordsAreAlwaysMultipleChoice() {
        withCleanState {
            let session = QuizSessionManager()
            let plan = words(4, repetitions: 0)
            session.prepareLessonSession(from: plan)
            for word in plan where session.exerciseTypes[word.id] != .listening {
                #expect(session.exerciseTypes[word.id] == .multipleChoice)
            }
        }
    }

    @Test func noListeningWhenTheFreeVoiceIsSpent() {
        withCleanState {
            spendAllFreeVoice()
            for _ in 0..<20 {
                let session = QuizSessionManager()
                session.prepareLessonSession(from: words(8))
                #expect(!session.exerciseTypes.values.contains(.listening))
                session.prepareMixedSession(from: words(8))
                #expect(!session.exerciseTypes.values.contains(.listening))
            }
        }
    }

    @Test func wordsHeardTodayCanStillBeListening() {
        withCleanState {
            guard NetworkMonitor.shared.isConnected else { return }
            spendAllFreeVoice()
            let plan = words(6)
            DailyLimitsManager.recordTTS(for: plan[4].word)
            let session = QuizSessionManager()
            session.prepareLessonSession(from: plan)
            let listening = plan.filter { session.exerciseTypes[$0.id] == .listening }
            #expect(listening.map(\.word) == [plan[4].word])
        }
    }

    @Test func listeningAndClozeNeverGetAReversedDirection() {
        withCleanState {
            UserDefaults.standard.set(true, forKey: AppStorageKeys.isPremium)
            let session = QuizSessionManager()
            session.prepareMixedSession(from: words(10, repetitions: 5))
            for item in session.queue {
                let type = session.exerciseTypes[item.id]
                if type == .listening || type == .cloze || type == .sentenceBuilding {
                    #expect(session.directionMap[item.id] == nil)
                } else {
                    #expect(session.directionMap[item.id] != nil)
                }
            }
        }
    }

    @Test func practiceSkipsUntranslatedWordsAndLongPhrasesAndRotates() {
        withCleanState {
            var pool = words(12)
            pool.append(TestWords.make("sans traduction", translation: nil, introduced: true))
            pool.append(TestWords.make("une phrase vraiment trop longue", introduced: true))
            let session = QuizSessionManager()
            session.prepareMixedSession(from: pool)
            let first = Set(session.queue.map(\.word))
            #expect(first.count == 10)
            #expect(!first.contains("sans traduction"))
            #expect(!first.contains("une phrase vraiment trop longue"))

            session.prepareMixedSession(from: pool)
            let second = Set(session.queue.map(\.word))
            #expect(second.contains("mot10") && second.contains("mot11"))
        }
    }

    @Test func streaksAndCompletion() {
        withCleanState {
            let session = QuizSessionManager()
            session.prepareLessonSession(from: words(4))
            for correct in [true, true, false, true] {
                session.recordAnswer(correct: correct)
                session.advance()
            }
            #expect(session.isComplete)
            #expect(session.correctCount == 3)
            #expect(session.bestStreak == 2)
            #expect(session.orderedResults == [true, true, false, true])
        }
    }

    @Test func anInterruptedSessionComesBack() {
        withCleanState {
            let session = QuizSessionManager()
            session.prepareLessonSession(from: words(5))
            session.recordAnswer(correct: true)
            session.advance()
            session.saveSession()

            let restored = QuizSessionManager()
            #expect(restored.restoreSession())
            #expect(restored.currentIndex == 1)
            #expect(restored.correctCount == 1)
            #expect(restored.queue.map(\.id) == session.queue.map(\.id))
            #expect(restored.exerciseTypes == session.exerciseTypes)
            restored.clearSavedSession()
            #expect(!QuizSessionManager().restoreSession())
        }
    }

    @Test func distractorsAreUniqueAndNeverTheAnswer() {
        let session = QuizSessionManager()
        var pool = words(6)
        pool.append(TestWords.make("doublon", translation: "СЛОВО1"))
        let item = QuizSessionManager.QuizItem(id: UUID(), word: "mot1", translation: "слово1", transcription: nil, tag: nil, example: nil)
        for _ in 0..<10 {
            let options = session.distractors(for: item, from: pool)
            #expect(options.count == 3)
            #expect(!options.map { $0.lowercased() }.contains("слово1"))
            #expect(Set(options.map { $0.lowercased() }).count == 3)
            let reversed = session.distractors(for: item, from: pool, reversed: true)
            #expect(!reversed.contains("mot1"))
        }
    }

    @Test func clozeFindsTheWordAndItsEndings() {
        #expect(ClozeMatcher.find(word: "maison", in: "Les maisons sont grandes.")?.form == "maisons")
        #expect(ClozeMatcher.find(word: "école", in: "Je vais à l'ECOLE.")?.form == "ECOLE")
        #expect(ClozeMatcher.find(word: "chat", in: "Il fait beau.") == nil)
        #expect(ClozeMatcher.find(word: "  ", in: "Rien.") == nil)
    }
}

@MainActor
struct HighlightTests {
    private func highlighted(_ example: String, word: String, forms: [String] = []) -> [String] {
        let marked = HighlightedExample.make(example: example, word: word, forms: forms, highlightColor: .systemRed)
        var parts: [String] = []
        for run in marked.runs where run.uiKit.foregroundColor == .systemRed {
            parts.append(String(marked[run.range].characters))
        }
        return parts
    }

    @Test func paintsTheHeadwordAndItsFormsInTheExample() {
        #expect(highlighted("J'aime le chat.", word: "chat") == ["chat"])
        #expect(highlighted("Nous sommes ici.", word: "être", forms: ["sommes"]) == ["sommes"])
    }

    @Test func doesNotPaintPartsOfOtherWords() {
        #expect(highlighted("Un achat rapide.", word: "chat").isEmpty)
        #expect(highlighted("C'est l'école.", word: "école") == ["école"])
        #expect(highlighted("我喜欢猫。", word: "猫") == ["猫"])
    }

    @Test func aHeadwordWithAnArticleStillLightsUpTheNoun() {
        #expect(highlighted("Compramos una sandía enorme.", word: "La sandía") == ["sandía"])
        #expect(highlighted("Tengo dos sandías.", word: "La sandía") == ["sandías"])
        #expect(highlighted("Ich sehe einen Hund.", word: "der Hund") == ["Hund"])
        #expect(highlighted("Caminamos por la orilla.", word: "La orilla") == ["la orilla"])
        #expect(highlighted("Un achat rapide.", word: "le chat").isEmpty)
        #expect(HighlightedExample.bareWord("chat") == nil)
    }

    @Test func keepsOnlyFormsThatReallyAppear() {
        let forms = HighlightedExample.relevantForms(
            ["suis", "es", "être", "sommes", "Sommes", "a very long phrase with many words"],
            headword: "être",
            texts: ["Je suis là.", "Nous sommes prêts."]
        )
        #expect(forms == ["suis", "sommes"])
    }
}

@MainActor
struct ConjugationDrillTests {
    private let present = ConjugationTense(
        name: "Présent",
        rows: [
            .init(person: "je", form: "suis"),
            .init(person: "tu", form: "es"),
            .init(person: "il", form: " "),
            .init(person: "nous", form: "—"),
            .init(person: "je", form: "suis")
        ]
    )

    @Test func skipsEmptyAndRepeatedRows() {
        let items = ConjugationDrill.items(from: [present])
        #expect(items.count == 2)
        #expect(Set(items.map(\.form)) == ["suis", "es"])
        #expect(ConjugationDrill.items(from: [present, present], limit: 1).count == 1)
    }

    @Test func gradesLikeTypingInPractice() {
        let item = ConjugationDrill.Item(tense: "Présent", person: "nous", form: "sommes")
        #expect(ConjugationDrill.grade("sommes", item: item) == .correct)
        #expect(ConjugationDrill.grade("  Sommes ", item: item) == .correct)
        #expect(ConjugationDrill.grade("nous sommes", item: item) == .correct)
        #expect(ConjugationDrill.grade("somes", item: item) == .almost)
        #expect(ConjugationDrill.grade("êtes", item: item) == .wrong)
        #expect(ConjugationDrill.grade("   ", item: item) == .normal)
    }

    @Test func formsThatIncludeThePronounStillMatch() {
        let item = ConjugationDrill.Item(tense: "Perfekt", person: "ich", form: "ich bin gegangen")
        #expect(ConjugationDrill.grade("ich bin gegangen", item: item) == .correct)
    }
}

struct SoundFXTests {
    @Test func countUpClimbsAndEndsOnTheTopTick() {
        for total in [1, 3, 8, 12, 20] {
            let ticks = (1...total).map { SoundFX.tick(step: $0, of: total) }
            let indices = ticks.compactMap { SoundFX.allCases.firstIndex(of: $0) }
            #expect(indices == indices.sorted())
            #expect(ticks.last == .tick11)
        }
    }

    @Test func resultTiersFollowTheScore() {
        #expect(SoundFX.result(percentage: 100) == .resultPerfect)
        #expect(SoundFX.result(percentage: 85) == .resultGreat)
        #expect(SoundFX.result(percentage: 50) == .resultGood)
        #expect(SoundFX.result(percentage: 10) == .resultTry)
    }

    @Test func everySoundShipsInTheBundle() {
        for sound in SoundFX.allCases {
            #expect(Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") != nil, "\(sound.rawValue)")
        }
    }
}

@MainActor
struct VoiceCharacterTests {
    @Test func picksTwoKnownTraitsInOrder() {
        #expect(VoiceCharacter.describe(["Warm", "Confident", "Clear"]) == "Warm · Confident")
        #expect(VoiceCharacter.describe(["articulate", "calm", "clear"]) == "Calm · Clear")
        #expect(VoiceCharacter.describe(["neutral", "clear"]) == "Clear")
    }

    @Test func mergesSynonymsAndSkipsUnknownWords() {
        #expect(VoiceCharacter.describe(["Soothing", "Calm", "Mysterious", "Upbeat"]) == "Calm · Cheerful")
    }

    @Test func voiceWithoutTraitsFallsBackToNativeAccent() {
        #expect(VoiceCharacter.describe([]) == nil)
        let voice = TTSVoice(id: "fr-FR-HenriNeural", name: "Henri", gender: "male")
        #expect(voice.character == String(localized: "Native accent"))
    }
}
