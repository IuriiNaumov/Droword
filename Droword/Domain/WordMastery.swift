import Foundation

enum WordMastery: Int, CaseIterable, Comparable {
    case new
    case learning
    case known
    case mastered

    static func < (lhs: WordMastery, rhs: WordMastery) -> Bool { lhs.rawValue < rhs.rawValue }

    static let knownIntervalDays = 6
    static let masteredIntervalDays = 21
    static let leechLapses = 3

    static func stage(of word: StoredWord) -> WordMastery {
        guard word.introduced else { return .new }
        if word.repetitions >= 2, word.intervalDays >= masteredIntervalDays { return .mastered }
        if word.repetitions >= 2, word.intervalDays >= knownIntervalDays { return .known }
        return .learning
    }

    static func isLeech(_ word: StoredWord) -> Bool {
        word.lapses >= leechLapses && stage(of: word) < .known
    }

    static func knownCount(in words: [StoredWord], language: String) -> Int {
        words.filter { $0.fromLanguage == language && stage(of: $0) >= .known }.count
    }

    static func slippingCount(in words: [StoredWord], language: String, now: Date = Date()) -> Int {
        let threshold = now.addingTimeInterval(-24 * 3600)
        return words.filter {
            $0.fromLanguage == language
                && $0.introduced
                && ($0.dueDate.map { $0 < threshold } ?? false)
        }.count
    }
}

enum LevelGoal {
    struct Step: Equatable {
        let level: String
        let target: Int
        let previous: Int

        func progress(known: Int) -> Double {
            let span = max(1, target - previous)
            return min(1, max(0, Double(known - previous) / Double(span)))
        }
    }

    static let ladder: [(level: String, words: Int)] = [
        ("A1", 250), ("A2", 500), ("B1", 1000), ("B2", 2000), ("C1", 4000), ("C2", 8000)
    ]

    static func next(after known: Int, above level: String? = nil) -> Step? {
        let floor = level.flatMap { current in ladder.firstIndex { $0.level == current } } ?? -1
        var previous = 0
        for (index, rung) in ladder.enumerated() {
            if known < rung.words, index > floor {
                return Step(level: rung.level, target: rung.words, previous: previous)
            }
            previous = rung.words
        }
        return nil
    }
}

enum WeekProgress {
    static let goalDays = 4

    static func weekDays(containing date: Date = Date(), calendar: Calendar = .current) -> [Date] {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    static func weekKey(for date: Date = Date(), calendar: Calendar = .current) -> String {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return DateFormatting.dayFormatter.string(from: start)
    }

    static func studiedDays(in days: [Date], activity: StudyActivityStore) -> Int {
        days.filter { activity.studied(on: $0) }.count
    }

    static func addedDays(_ words: [StoredWord], calendar: Calendar = .current) -> Set<Date> {
        Set(words.map { calendar.startOfDay(for: $0.dateAdded) })
    }

    static func isActive(_ day: Date, studied: Bool, addedDays: Set<Date>, calendar: Calendar = .current) -> Bool {
        studied || addedDays.contains(calendar.startOfDay(for: day))
    }

    static func knownBaseline(currentKnown: Int, language: String, now: Date = Date()) -> Int {
        let defaults = UserDefaults.standard
        let key = AppStorageKeys.knownBaseline(week: weekKey(for: now), language: language)
        if defaults.object(forKey: key) == nil {
            defaults.set(currentKnown, forKey: key)
            return currentKnown
        }
        return defaults.integer(forKey: key)
    }
}
