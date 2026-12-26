import Foundation

enum ReviewInbox {
    static let key = "reviewInbox.pending"

    struct Entry: Codable, Equatable {
        let id: UUID
        let remembered: Bool
        let date: Date
    }

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func append(id: UUID, remembered: Bool, date: Date = Date()) {
        var entries = load()
        entries.removeAll { $0.id == id }
        entries.append(Entry(id: id, remembered: remembered, date: date))
        save(Array(entries.suffix(200)))
    }

    static func graded(_ word: StoredWord, by entry: Entry) -> StoredWord? {
        guard word.introduced, word.id == entry.id else { return nil }
        let state = SchedulingState(
            easeFactor: word.easeFactor,
            intervalDays: word.intervalDays,
            repetitions: word.repetitions,
            lapses: word.lapses
        )
        let result = SRSScheduler.scheduleQuiz(state: state, correct: entry.remembered, now: entry.date)
        var copy = word
        copy.easeFactor = result.state.easeFactor
        copy.intervalDays = result.state.intervalDays
        copy.repetitions = result.state.repetitions
        copy.lapses = result.state.lapses
        copy.dueDate = result.dueDate
        return copy
    }

    static func drain() -> [Entry] {
        let entries = load()
        if !entries.isEmpty {
            defaults.removeObject(forKey: key)
        }
        return entries
    }

    private static func load() -> [Entry] {
        guard let data = defaults.data(forKey: key),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return entries
    }

    private static func save(_ entries: [Entry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: key)
    }
}

extension Notification.Name {
    static let reviewInboxChanged = Notification.Name("reviewInboxChanged")
}

extension WordsStore {
    @discardableResult
    func applyReviewInbox() -> Int {
        let entries = ReviewInbox.drain()
        guard !entries.isEmpty else { return 0 }
        var applied = 0
        for entry in entries {
            guard let word = words.first(where: { $0.id == entry.id }),
                  let graded = ReviewInbox.graded(word, by: entry) else { continue }
            updateScheduling(
                for: word.id,
                easeFactor: graded.easeFactor,
                intervalDays: graded.intervalDays,
                repetitions: graded.repetitions,
                lapses: graded.lapses,
                dueDate: graded.dueDate
            )
            applied += 1
        }
        if applied > 0 {
            StudyActivityStore.shared.recordStudy()
        }
        return applied
    }
}
