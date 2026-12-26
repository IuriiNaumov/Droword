import Foundation
import Testing
@testable import Droword

@MainActor
struct IncomingLinkTests {
    private func url(_ string: String) -> URL {
        URL(string: string) ?? URL(fileURLWithPath: "/")
    }

    @Test func appLinksOpenTheRightScreen() {
        #expect(IncomingLink.parse(url("droword://scan")) == .scan)
        #expect(IncomingLink.parse(url("droword://extract")) == .extract)
        #expect(IncomingLink.parse(url("droword://add")) == .add(word: ""))
        #expect(IncomingLink.parse(url("droword://add?word=le%20chat")) == .add(word: "le chat"))
        #expect(IncomingLink.parse(url("droword://dictionary")) == .other(host: "dictionary"))
        #expect(IncomingLink.parse(url("droword://lesson")) == .other(host: "lesson"))
    }

    @Test func foreignAndBrokenLinksAreIgnored() {
        #expect(IncomingLink.parse(url("https://example.com/w/abc")) == nil)
        #expect(IncomingLink.parse(url("droword://word/not-a-card")) == nil)
        #expect(IncomingLink.parse(url("droword://list/%%%")) == nil)
    }

    @Test func sharedCardsAndListsComeThroughBothLinkKinds() throws {
        let word = TestWords.make("la maison", translation: "дом")
        let web = try #require(SharedWordLink.url(for: word))
        guard case .sharedWord(let payload)? = IncomingLink.parse(web) else {
            Issue.record("web card link not recognised")
            return
        }
        #expect(payload.w == "la maison")

        let token = web.path.replacingOccurrences(of: SharedWordLink.pathPrefix, with: "")
        guard case .sharedWord(let same)? = IncomingLink.parse(url("droword://word/\(token)")) else {
            Issue.record("app card link not recognised")
            return
        }
        #expect(same == payload)

        let list = try #require(SharedWordLink.listURL(for: [word, TestWords.make("le pain")]))
        guard case .sharedList(let shared)? = IncomingLink.parse(list) else {
            Issue.record("list link not recognised")
            return
        }
        #expect(shared.ws.map(\.w) == ["la maison", "le pain"])
    }
}

@MainActor
struct ShareRoutingTests {
    @Test func shortTextIsAWordAndLongTextIsAPassage() {
        #expect(!ShareRouting.shouldExtractPassage("bonjour"))
        #expect(!ShareRouting.shouldExtractPassage("prendre le train"))
        #expect(ShareRouting.shouldExtractPassage("Je prends le train tous les matins."))
        #expect(ShareRouting.shouldExtractPassage("chat\nchien"))
        #expect(ShareRouting.shouldExtractPassage(String(repeating: "a", count: 81)))
    }

    @Test func theWordComesFromTheFirstLine() {
        #expect(ShareRouting.firstUsableToken(from: "\n  la mer  \nautre") == "la mer")
        let long = String(repeating: "x", count: 90) + " fin"
        #expect(ShareRouting.firstUsableToken(from: long) == String(repeating: "x", count: 90))
    }

    @Test func theAddLinkKeepsTheWholeWord() throws {
        for word in ["rock & roll", "a+b", "c'est ça", "что=это", "why?", "#1", "日本語"] {
            let link = try #require(ShareRouting.addURL(word: word))
            #expect(IncomingLink.parse(link) == .add(word: word))
        }
    }
}

@MainActor
struct DeviceCountTests {
    private let now = TestWords.date("2026-05-10 12:00")

    private func word(_ text: String, introduced: Bool = true, dueIn hours: Double, language: String = "Français", translation: String? = "перевод") -> StoredWord {
        var word = TestWords.make(text, translation: translation, language: language, introduced: introduced)
        word.dueDate = now.addingTimeInterval(hours * 3600)
        return word
    }

    @Test func onlyIntroducedWordsOfTheCurrentLanguageAreDue() {
        let words = [
            word("dû", dueIn: -2),
            word("plus tard", dueIn: 5),
            word("nouveau", introduced: false, dueIn: -2),
            word("otro", dueIn: -2, language: "Español"),
            word("vide", dueIn: -1, translation: "")
        ]
        let due = WatchBridge.dueWords(words, language: "Français", now: now)
        #expect(due.map(\.word) == ["dû"])
        #expect(words.filter { WordDue.isDue(introduced: $0.introduced, dueDate: $0.dueDate, now: now) && WordDue.isInLanguage($0.fromLanguage, learning: "Français") }.count == 2)
    }

    @Test func theOldestReviewComesFirstAndTheWatchGetsTwentyAtMost() {
        let words = (0..<25).map { word("w\($0)", dueIn: -Double($0)) }
        let due = WatchBridge.dueWords(words, language: "Français", now: now)
        #expect(due.first?.word == "w24")
        let cards = WatchBridge.cards(for: due)
        #expect(cards.count == WatchBridge.maxCards)
        #expect(cards.first?["w"] == "w24")
        #expect(cards.first?["t"] == "перевод")
    }

    @Test func wordsWithoutALanguageStillCountOnTheWidget() {
        #expect(WordDue.isInLanguage(nil, learning: "Français"))
        #expect(WordDue.isInLanguage("Français", learning: nil))
        #expect(WordDue.isInLanguage("Français", learning: ""))
        #expect(!WordDue.isInLanguage("Español", learning: "Français"))
    }

    @Test func watchGradesBecomeInboxEntries() {
        let id = UUID()
        let entries = WatchBridge.entries(fromGrades: [
            ["id": id.uuidString, "remembered": true, "ts": now.timeIntervalSince1970],
            ["id": "broken", "remembered": true],
            ["id": id.uuidString]
        ], now: now)
        #expect(entries == [
            ReviewInbox.Entry(id: id, remembered: true, date: now),
            ReviewInbox.Entry(id: id, remembered: false, date: now)
        ])
    }

    @Test func flushHandsTheWidgetAFreshSnapshot() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("droword-widget-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let defaults = TestWords.isolatedDefaults()
        defaults.set(true, forKey: "WordsStore.autoIntroducedPending")
        try JSONEncoder().encode([word("dû", dueIn: -1), word("nouveau", introduced: false, dueIn: -1)])
            .write(to: dir.appendingPathComponent("words.json"))
        let store = WordsStore(directory: dir, sharedDefaults: defaults, legacyDefaults: TestWords.isolatedDefaults(), syncsWithICloud: false)
        store.flushPendingSave()

        struct Snapshot: Decodable {
            let word: String
            let introduced: Bool
            let dueDate: Date?
            let fromLanguage: String?
        }
        let data = try #require(defaults.data(forKey: "WordsStore.words"))
        let snapshot = try JSONDecoder().decode([Snapshot].self, from: data)
        #expect(snapshot.map(\.word) == ["dû", "nouveau"])
        let due = snapshot.filter { WordDue.isDue(introduced: $0.introduced, dueDate: $0.dueDate, now: now) }
        #expect(due.map(\.word) == ["dû"])
        #expect(snapshot.allSatisfy { $0.fromLanguage == "Français" })
    }
}
