import Foundation

@MainActor
enum MarketingSeed {
    static let flag = "-marketing"

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(flag)
    }

    struct Entry: Decodable {
        let word: String
        let translation: String
        let type: String
        let transcription: String
        let example: String
        var explanation: String?
        var collocations: [String]?
        var forms: [String]?
        var tag: String?
        var reaction: String?
    }

    struct Content: Decodable {
        let native: String
        let learning: String
        let level: String
        let userName: String
        let due: [Entry]
        let known: [[String]]
        let steps: [PathStep]
        let stepsDone: Int
        let stepContent: StepContent
        let mistakes: [[String]]
        let story: StoryResult
        let storySeeds: [[String]]
    }

    static func apply() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1),
              let data = FileManager.default.contents(atPath: arguments[index + 1]),
              let content = try? JSONDecoder().decode(Content.self, from: data)
        else { return }

        let defaults = UserDefaults.standard
        let shared = UserDefaults(suiteName: appGroupID)
        for store in [defaults, shared].compactMap({ $0 }) {
            store.set(content.native, forKey: "nativeLanguage")
            store.set(content.learning, forKey: "learningLanguage")
        }
        if let levels = try? JSONEncoder().encode([content.learning: content.level]) {
            defaults.set(levels, forKey: "learningLevelsByLanguage")
        }
        defaults.set(content.userName, forKey: AppStorageKeys.userName)
        defaults.set(true, forKey: AppStorageKeys.showHomeReading)
        if let start = Calendar.current.date(byAdding: .day, value: -32, to: Date()) {
            defaults.set(DateFormatting.dayFormatter.string(from: start), forKey: AppStorageKeys.firstUseDate)
        }
        seedWords(content)
        seedStudyDays()
        seedPath(content)
        seedStory(content)
    }

    private static func seedWords(_ content: Content) {
        let now = Date()
        let day: TimeInterval = 86_400
        var words: [StoredWord] = []
        for (index, entry) in content.due.enumerated() {
            words.append(StoredWord(
                word: entry.word,
                type: entry.type,
                translation: entry.translation,
                example: entry.example,
                explanation: entry.explanation,
                transcription: entry.transcription,
                tag: entry.tag,
                dateAdded: now.addingTimeInterval(-Double(index) * 3_600 - 600),
                fromLanguage: content.learning,
                toLanguage: content.native,
                intervalDays: 1,
                repetitions: 1,
                dueDate: now.addingTimeInterval(-3_600),
                collocations: entry.collocations ?? [],
                forms: entry.forms ?? [],
                formsResolved: true,
                reaction: entry.reaction,
                introduced: true
            ))
        }
        for (index, pair) in content.known.enumerated() where pair.count == 3 {
            let mastered = index % 4 == 0
            words.append(StoredWord(
                word: pair[0],
                type: "",
                translation: pair[1],
                example: pair[2],
                dateAdded: now.addingTimeInterval(-day * Double(3 + index)),
                fromLanguage: content.learning,
                toLanguage: content.native,
                intervalDays: mastered ? 30 : 8 + index % 5,
                repetitions: 4,
                dueDate: now.addingTimeInterval(day * Double(2 + index % 6)),
                formsResolved: true,
                introduced: true
            ))
        }
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = try? JSONEncoder().encode(words) {
            try? data.write(to: container.appendingPathComponent("words.json"), options: .atomic)
        }
        UserDefaults.standard.set(
            max(0, content.known.count - 9),
            forKey: AppStorageKeys.knownBaseline(week: WeekProgress.weekKey(), language: content.learning)
        )
    }

    private static func seedStudyDays() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var days: [String] = []
        var sessions: [[String: Double]] = []
        for offset in 1...24 where offset % 5 != 3 {
            if let date = calendar.date(byAdding: .day, value: -offset, to: today) {
                days.append(DateFormatting.dayFormatter.string(from: date))
                let noon = date.addingTimeInterval(12 * 3_600)
                sessions.append(["date": noon.timeIntervalSinceReferenceDate, "seconds": Double(300 + offset % 4 * 90)])
            }
        }
        UserDefaults.standard.set(days, forKey: "studyActivity.days")
        if let data = try? JSONSerialization.data(withJSONObject: sessions) {
            UserDefaults.standard.set(data, forKey: "StudyTimeTracker.sessions")
        }
    }

    private static func seedPath(_ content: Content) {
        var state = LearningPathState()
        state.level = content.level
        state.native = content.native
        state.steps = content.steps
        let now = Date()
        for (index, step) in content.steps.prefix(content.stepsDone).enumerated() {
            state.done[step.id] = now.addingTimeInterval(-86_400 * Double(content.stepsDone - index))
        }
        if content.steps.indices.contains(content.stepsDone) {
            state.contents[content.steps[content.stepsDone].id] = content.stepContent
        }
        state.mistakes = content.mistakes.enumerated().compactMap { index, pair in
            guard pair.count == 2 else { return nil }
            return MistakeEntry(label: pair[0], fix: pair[1], date: now.addingTimeInterval(-86_400 * Double(index + 1)))
        }
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: AppStorageKeys.learningPath(for: content.learning))
        }
    }

    private static func seedStory(_ content: Content) {
        let seeds = content.storySeeds.compactMap { pair -> StorySeed? in
            guard pair.count == 2 else { return nil }
            return StorySeed(id: UUID(), word: pair[0], translation: pair[1], forms: [])
        }
        StoryArchive.save(SavedReading(day: DateFormatting.todayString, result: content.story, seeds: seeds))
    }
}
