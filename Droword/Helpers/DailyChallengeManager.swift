import Foundation
import Combine

enum ChallengeType: String, Codable, CaseIterable {
    case addWords
    case perfectQuiz
    case practiceQuiz
    case reviewWords
    case studyTime
    case addTaggedWords

    var icon: String {
        switch self {
        case .addWords:       return "plus.circle"
        case .perfectQuiz:    return "star"
        case .practiceQuiz:   return "brain.head.profile"
        case .reviewWords:    return "arrow.clockwise"
        case .studyTime:      return "clock"
        case .addTaggedWords: return "tag"
        }
    }
}

struct DailyChallenge: Codable, Identifiable {
    let id: UUID
    let type: ChallengeType
    let title: String
    let description: String
    let targetValue: Int
    var currentValue: Int
    let date: String

    var isCompleted: Bool { currentValue >= targetValue }
    var progress: Double { min(1.0, Double(currentValue) / Double(max(1, targetValue))) }

    var localizedTitle: String {
        switch type {
        case .addWords:       return String(localized: "Word Collector")
        case .perfectQuiz:    return String(localized: "Perfect Score")
        case .practiceQuiz:   return String(localized: "Quiz Machine")
        case .reviewWords:    return String(localized: "Memory Keeper")
        case .studyTime:      return String(localized: "Dedicated Learner")
        case .addTaggedWords: return String(localized: "Organizer")
        }
    }

    var localizedDescription: String {
        switch type {
        case .addWords:       return String(localized: "Add \(targetValue) new words")
        case .perfectQuiz:    return String(localized: "Complete a quiz with 100%")
        case .practiceQuiz:   return String(localized: "Complete \(targetValue) quizzes")
        case .reviewWords:    return String(localized: "Review \(targetValue) due words")
        case .studyTime:      return String(localized: "Study for \(targetValue) minutes")
        case .addTaggedWords: return String(localized: "Add \(targetValue) tagged words")
        }
    }
}

@MainActor
final class DailyChallengeManager: ObservableObject {
    static let shared = DailyChallengeManager()

    @Published private(set) var challenges: [DailyChallenge] = []

    private let storageKey = "DailyChallengeManager.challenges"
    private let lastDateKey = "DailyChallengeManager.lastDate"
    private let totalCompletedKey = "DailyChallengeManager.totalCompleted"
    private let dismissedDateKey = "DailyChallengeManager.dismissedDate"

    @Published private(set) var totalCompleted: Int = 0
    @Published private(set) var isDismissedForToday: Bool = false

    private let defaults: UserDefaults
    private let today: () -> String

    init(defaults: UserDefaults = .standard, today: (() -> String)? = nil) {
        self.defaults = defaults
        self.today = today ?? { DateFormatting.todayString }
        totalCompleted = defaults.integer(forKey: totalCompletedKey)
        loadOrGenerate()
        syncDismissedState()
    }

    var todayString: String {
        today()
    }

    var allCompleted: Bool {
        challenges.allSatisfy { $0.isCompleted }
    }

    var completedCount: Int {
        challenges.filter { $0.isCompleted }.count
    }

    var showsOnHome: Bool {
        !isDismissedForToday
    }

    func dismissCompletedForToday() {
        guard allCompleted else { return }
        defaults.set(todayString, forKey: dismissedDateKey)
        isDismissedForToday = true
    }

    private func syncDismissedState() {
        isDismissedForToday = defaults.string(forKey: dismissedDateKey) == todayString
    }

    func recordWordsAdded(count: Int) {
        updateChallenge(of: .addWords, increment: count)
        updateChallenge(of: .addTaggedWords, increment: 0)
    }

    func recordTaggedWordAdded() {
        updateChallenge(of: .addTaggedWords, increment: 1)
    }

    func recordQuizCompleted(score: Int, total: Int) {
        updateChallenge(of: .practiceQuiz, increment: 1)
        if score == total && total > 0 {
            updateChallenge(of: .perfectQuiz, increment: 1)
        }
    }

    func recordWordsReviewed(count: Int) {
        updateChallenge(of: .reviewWords, increment: count)
    }

    func updateStudyMinutes(_ totalMinutesToday: Int) {
        refreshIfNeeded()
        guard let idx = challenges.firstIndex(where: { $0.type == .studyTime }) else { return }
        let wasCompleted = challenges[idx].isCompleted
        challenges[idx].currentValue = totalMinutesToday
        if !wasCompleted && challenges[idx].isCompleted {
            totalCompleted += 1
            defaults.set(totalCompleted, forKey: totalCompletedKey)
        }
        save()
    }

    private func updateChallenge(of type: ChallengeType, increment: Int) {
        refreshIfNeeded()
        guard let idx = challenges.firstIndex(where: { $0.type == type && !$0.isCompleted }) else { return }
        let wasCompleted = challenges[idx].isCompleted
        challenges[idx].currentValue += increment
        if !wasCompleted && challenges[idx].isCompleted {
            totalCompleted += 1
            defaults.set(totalCompleted, forKey: totalCompletedKey)
        }
        save()
    }

    private func loadOrGenerate() {
        let today = todayString
        let lastDate = defaults.string(forKey: lastDateKey) ?? ""

        if lastDate == today, let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([DailyChallenge].self, from: data) {
            challenges = decoded
        } else {
            challenges = generateChallenges(for: today)
            defaults.set(today, forKey: lastDateKey)
            save()
        }
        syncDismissedState()
    }

    func refreshIfNeeded() {
        let today = todayString
        let lastDate = defaults.string(forKey: lastDateKey) ?? ""
        if lastDate != today {
            challenges = generateChallenges(for: today)
            defaults.set(today, forKey: lastDateKey)
            save()
        }
        syncDismissedState()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(challenges) {
            defaults.set(data, forKey: storageKey)
        }
    }

    var dailyGoalChallenge: DailyChallenge? {
        challenges.first(where: { $0.type == .addWords })
    }

    private func generateChallenges(for date: String) -> [DailyChallenge] {
        let goalConfig = challengeConfig(for: .addWords)
        let goalChallenge = DailyChallenge(
            id: UUID(),
            type: .addWords,
            title: goalConfig.title,
            description: goalConfig.description,
            targetValue: goalConfig.target,
            currentValue: 0,
            date: date
        )

        let otherTypes = ChallengeType.allCases.filter { $0 != .addWords }.shuffled()
        let extras = Array(otherTypes.prefix(2)).map { type in
            let config = challengeConfig(for: type)
            return DailyChallenge(
                id: UUID(),
                type: type,
                title: config.title,
                description: config.description,
                targetValue: config.target,
                currentValue: 0,
                date: date
            )
        }

        return [goalChallenge] + extras
    }

    private func challengeConfig(for type: ChallengeType) -> (title: String, description: String, target: Int) {
        switch type {
        case .addWords:
            let count = [3, 5, 7].randomElement()!
            return (String(localized: "Word Collector"), String(localized: "Add \(count) new words"), count)

        case .perfectQuiz:
            return (String(localized: "Perfect Score"), String(localized: "Complete a quiz with 100%"), 1)

        case .practiceQuiz:
            let count = [2, 3].randomElement()!
            return (String(localized: "Quiz Machine"), String(localized: "Complete \(count) quizzes"), count)

        case .reviewWords:
            let count = [5, 8, 10].randomElement()!
            return (String(localized: "Memory Keeper"), String(localized: "Review \(count) due words"), count)

        case .studyTime:
            let minutes = [5, 10, 15].randomElement()!
            return (String(localized: "Dedicated Learner"), String(localized: "Study for \(minutes) minutes"), minutes)

        case .addTaggedWords:
            let count = [2, 3].randomElement()!
            return (String(localized: "Organizer"), String(localized: "Add \(count) tagged words"), count)
        }
    }
}
