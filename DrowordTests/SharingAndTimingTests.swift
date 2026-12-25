import Foundation
import Testing
@testable import Droword

@MainActor
struct SharedWordLinkTests {
    @Test func singleWordRoundTrip() throws {
        var word = TestWords.make("la orilla", translation: "берег")
        word.transcription = "la oˈɾiʎa"
        let url = try #require(SharedWordLink.url(for: word))
        #expect(url.host == SharedWordLink.host)
        let payload = try #require(SharedWordLink.payload(from: url))
        #expect(payload.w == "la orilla")
        #expect(payload.t == "берег")
        #expect(payload.p == "la oˈɾiʎa")
        #expect(payload.f == TestWords.language)
    }

    @Test func compactLinkDropsLongFields() throws {
        let word = TestWords.make("casa")
        let full = try #require(SharedWordLink.url(for: word))
        let compact = try #require(SharedWordLink.url(for: word, compact: true))
        #expect(compact.absoluteString.count < full.absoluteString.count)
        #expect(SharedWordLink.payload(from: compact)?.e == nil)
    }

    @Test func customSchemeIsAccepted() throws {
        let url = try #require(SharedWordLink.url(for: TestWords.make("gato")))
        let token = url.lastPathComponent
        let custom = try #require(URL(string: "droword://word/\(token)"))
        #expect(SharedWordLink.payload(from: custom)?.w == "gato")
    }

    @Test func rejectsGarbage() {
        #expect(SharedWordLink.payload(from: URL(string: "https://example.com/w/abc")!) == nil)
        #expect(SharedWordLink.payload(from: URL(string: "https://\(SharedWordLink.host)/w/@@@")!) == nil)
        #expect(SharedWordLink.listPayload(from: URL(string: "droword://list/notbase64!")!) == nil)
    }

    @Test func listRoundTripKeepsOneLanguageAndCaps() throws {
        var words = (0..<25).map { TestWords.make("w\($0)") }
        words.insert(TestWords.make("foreign", language: "Elsewhere"), at: 3)
        let url = try #require(SharedWordLink.listURL(for: words))
        let list = try #require(SharedWordLink.listPayload(from: url))
        #expect(list.ws.count == SharedWordLink.maxListWords)
        #expect(!list.ws.contains { $0.w == "foreign" })
        #expect(list.words.allSatisfy { $0.f == TestWords.language && $0.n == TestWords.native })
    }

    @Test func payloadBecomesStoredWord() {
        let payload = SharedWordPayload(word: TestWords.make("perro", translation: "собака"))
        let stored = payload.storedWord()
        #expect(stored.word == "perro")
        #expect(stored.translation == "собака")
        #expect(!stored.needsEnrichment)
        var bare = payload
        bare.t = nil
        #expect(bare.storedWord().needsEnrichment)
    }
}

@MainActor
struct ReminderTimingTests {
    private func prefs(hour: Int, minute: Int = 0, enabled: Bool = true) -> NotificationPreferences {
        let defaults = TestWords.isolatedDefaults()
        defaults.set(enabled, forKey: AppStorageKeys.notifDailyReminderEnabled)
        defaults.set(hour, forKey: AppStorageKeys.notifDailyReminderHour)
        defaults.set(minute, forKey: AppStorageKeys.notifDailyReminderMinute)
        return NotificationPreferences.fromDefaults(defaults)
    }

    private func log(_ times: [String], in defaults: UserDefaults) {
        for time in times {
            ReminderTiming.record(now: TestWords.date(time), defaults: defaults)
        }
    }

    @Test func needsFiveDays() {
        let defaults = TestWords.isolatedDefaults()
        log(["2026-12-20 21:10", "2026-12-21 21:05", "2026-12-22 20:55", "2026-12-23 21:20"], in: defaults)
        let now = TestWords.date("2026-12-24 22:00")
        #expect(ReminderTiming.usualMinute(now: now, defaults: defaults) == nil)
    }

    @Test func suggestsTheUsualTimeRoundedDown() {
        let defaults = TestWords.isolatedDefaults()
        log(["2026-12-19 21:10", "2026-12-20 21:05", "2026-12-21 20:55", "2026-12-22 21:20", "2026-12-23 21:40"], in: defaults)
        let now = TestWords.date("2026-12-24 22:00")
        let suggestion = ReminderTiming.suggestion(prefs: prefs(hour: 12), notificationsOn: true, now: now, defaults: defaults)
        #expect(suggestion?.hour == 21)
        #expect(suggestion?.minute == 0)
    }

    @Test func onlyOneEntryPerDay() {
        let defaults = TestWords.isolatedDefaults()
        log(["2026-12-19 08:00", "2026-12-19 23:00"], in: defaults)
        log(["2026-12-20 08:10", "2026-12-21 08:20", "2026-12-22 08:05", "2026-12-23 08:15"], in: defaults)
        let now = TestWords.date("2026-12-24 09:00")
        #expect(ReminderTiming.usualMinute(now: now, defaults: defaults) == 8 * 60 + 10)
    }

    @Test func staysQuietWhenCloseOrOffOrRecentlyOffered() {
        let defaults = TestWords.isolatedDefaults()
        log(["2026-12-19 21:10", "2026-12-20 21:05", "2026-12-21 20:55", "2026-12-22 21:20", "2026-12-23 21:40"], in: defaults)
        let now = TestWords.date("2026-12-24 22:00")
        #expect(ReminderTiming.suggestion(prefs: prefs(hour: 20), notificationsOn: true, now: now, defaults: defaults) == nil)
        #expect(ReminderTiming.suggestion(prefs: prefs(hour: 12), notificationsOn: false, now: now, defaults: defaults) == nil)
        #expect(ReminderTiming.suggestion(prefs: prefs(hour: 12, enabled: false), notificationsOn: true, now: now, defaults: defaults) == nil)
        ReminderTiming.markOffered(now: now, defaults: defaults)
        #expect(ReminderTiming.suggestion(prefs: prefs(hour: 12), notificationsOn: true, now: now, defaults: defaults) == nil)
    }
}

@MainActor
struct ContextFinderTests {
    @Test func findsTheSentenceWithTheWord() {
        let text = "Fuimos al mar. Caminamos por la orilla al atardecer. Luego cenamos."
        #expect(ContextFinder.sentence(for: "orilla", in: text) == "Caminamos por la orilla al atardecer.")
    }

    @Test func skipsTheCardExample() {
        let text = "Caminamos por la orilla. La orilla estaba fría."
        let found = ContextFinder.sentence(for: "orilla", in: text, excluding: "Caminamos por la orilla.")
        #expect(found == "La orilla estaba fría.")
    }

    @Test func nothingWhenMissing() {
        #expect(ContextFinder.sentence(for: "perro", in: "El gato duerme.") == nil)
    }
}
