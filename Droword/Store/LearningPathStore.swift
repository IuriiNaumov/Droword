import Foundation
import Combine

struct MistakeEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    let label: String
    let fix: String
    let date: Date
    var resolved = false
}

struct LevelResult: Codable, Equatable {
    let date: Date
    let level: String
    let correct: Int
    let total: Int
}

struct WeakTopic: Equatable, Identifiable {
    let label: String
    let count: Int
    let fixes: [String]

    var id: String { label }
}

struct LearningPathState: Codable, Equatable {
    var level: String = ""
    var steps: [PathStep] = []
    var done: [String: Date] = [:]
    var contents: [String: StepContent] = [:]
    var mistakes: [MistakeEntry] = []
    var checks: [LevelResult] = []
    var finishedTitles: [String] = []
    var lastStepDay: String? = nil
    var native: String? = nil
    var completedPaths: Int? = nil
    var freeCheck: Bool? = nil
    var finishCelebrated: Bool? = nil
    var alphabetCleared: Bool? = nil
}

struct PathReminder: Equatable {
    let number: Int
    let title: String
}

extension LearningPathState {
    func reminder(dayOffset: Int, now: Date = Date()) -> PathReminder? {
        guard let nextIndex = steps.firstIndex(where: { done[$0.id] == nil }) else { return nil }
        let doneToday = lastStepDay == LearningPathStore.dayKey(now)
        if doneToday, dayOffset == 0 { return nil }
        return PathReminder(number: nextIndex + 1, title: steps[nextIndex].title)
    }

    func topWeakLabel(now: Date = Date()) -> String? {
        let cutoff = now.addingTimeInterval(-30 * 24 * 3600)
        let open = mistakes.filter { !$0.resolved && $0.date >= cutoff }
        let counts = Dictionary(grouping: open, by: \.label).mapValues(\.count)
        guard let best = counts.max(by: { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }),
              best.value >= 2 else { return nil }
        return best.key
    }

    static func load(language: String, defaults: UserDefaults = .standard) -> LearningPathState? {
        guard let data = defaults.data(forKey: AppStorageKeys.learningPath(for: language)) else { return nil }
        return try? JSONDecoder().decode(LearningPathState.self, from: data)
    }
}

@MainActor
final class LearningPathStore: ObservableObject {
    static let shared = LearningPathStore()

    static let fixPrefix = "fix-"
    static let levelCheckInterval: TimeInterval = 30 * 24 * 3600
    static let levelCheckMinWords = 15

    @Published private(set) var state = LearningPathState()
    @Published private(set) var isLoadingPath = false
    @Published private(set) var pathFailed = false
    private var loadingKey: String?

    private(set) var language = ""
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func use(language: String) {
        guard language != self.language else { return }
        self.language = language
        pathFailed = false
        if let data = defaults.data(forKey: AppStorageKeys.learningPath(for: language)),
           let decoded = try? JSONDecoder().decode(LearningPathState.self, from: data) {
            state = decoded
        } else {
            state = LearningPathState()
        }
    }

    private func save() {
        guard !language.isEmpty, let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: AppStorageKeys.learningPath(for: language))
    }

    var hasPath: Bool { !state.steps.isEmpty }

    var nextStep: PathStep? {
        state.steps.first { state.done[$0.id] == nil }
    }

    var upcoming: [PathStep] {
        Array(state.steps.filter { state.done[$0.id] == nil }.dropFirst())
    }

    var isFinished: Bool {
        hasPath && nextStep == nil
    }

    var pathsDone: Int {
        state.completedPaths ?? 0
    }

    var needsFinishCelebration: Bool {
        isFinished && state.finishCelebrated != true
    }

    func markFinishCelebrated() {
        state.finishCelebrated = true
        save()
    }

    func startNextPath() {
        state.steps = []
        state.done = [:]
        state.contents = state.contents.filter { $0.key.hasPrefix(Self.fixPrefix) }
        state.finishCelebrated = nil
        save()
    }

    var doneCount: Int {
        state.steps.filter { state.done[$0.id] != nil }.count
    }

    var stepNumber: Int {
        min(doneCount + 1, max(state.steps.count, 1))
    }

    func isDone(_ step: PathStep) -> Bool {
        state.done[step.id] != nil
    }

    func stepDoneToday(now: Date = Date()) -> Bool {
        state.lastStepDay == Self.dayKey(now)
    }

    func canStartNewStep(isPremium: Bool, now: Date = Date()) -> Bool {
        isPremium || !stepDoneToday(now: now)
    }

    func needsPath(level: String, native: String? = nil) -> Bool {
        let nativeChanged = native != nil && state.native != nil && state.native != native
        let levelChanged = state.level != level && (doneCount == 0 || isFinished)
        return state.steps.isEmpty || levelChanged || nativeChanged || hasOldAlphabetSteps
    }

    var hasOldAlphabetSteps: Bool {
        guard state.alphabetCleared != true else { return false }
        return state.steps.contains { ($0.id.hasPrefix("script-") || $0.teachesScript) && state.done[$0.id] == nil }
    }

    func ensurePath(learningLanguage: String, nativeLanguage: String, level: String, knownWords: [String]) async {
        use(language: learningLanguage)
        if state.native == nil, !state.steps.isEmpty {
            state.native = nativeLanguage
            save()
        }
        let key = learningLanguage + "|" + level + "|" + nativeLanguage
        guard needsPath(level: level, native: nativeLanguage), loadingKey != key else { return }
        loadingKey = key
        isLoadingPath = true
        pathFailed = false
        defer {
            if loadingKey == key {
                loadingKey = nil
                isLoadingPath = false
            }
        }
        do {
            let steps = try await ClaudeLearn.path(
                learningLanguage: learningLanguage,
                nativeLanguage: nativeLanguage,
                level: level,
                knownWords: Array(knownWords.prefix(40)),
                doneTitles: Array(state.finishedTitles.suffix(30))
            )
            guard language == learningLanguage, loadingKey == key else { return }
            state.alphabetCleared = true
            replacePath(steps, level: level, native: nativeLanguage)
        } catch is CancellationError {
        } catch {
            if loadingKey == key, (error as? URLError)?.code != .cancelled {
                pathFailed = true
            }
        }
    }

    func replacePath(_ steps: [PathStep], level: String, native: String? = nil) {
        if let native, state.native != nil, state.native != native {
            state.contents = [:]
        }
        var seen = Set<String>()
        let unique = steps
            .map { step in
                step.id.hasPrefix(Self.fixPrefix)
                    ? PathStep(id: "step-" + step.id.dropFirst(Self.fixPrefix.count), kind: step.kind, title: step.title, goal: step.goal)
                    : step
            }
            .filter { seen.insert($0.id).inserted }
        let keep = Set(unique.map(\.id))
        state.contents = state.contents.filter { keep.contains($0.key) || $0.key.hasPrefix(Self.fixPrefix) }
        state.done = state.done.filter { keep.contains($0.key) }
        state.steps = unique
        state.level = level
        if let native { state.native = native }
        save()
    }

    func seed(_ content: StepContent, for step: PathStep) {
        state.contents[step.id] = content
    }

    func cachedContent(for step: PathStep) -> StepContent? {
        state.contents[step.id]
    }

    func content(
        for step: PathStep,
        learningLanguage: String,
        nativeLanguage: String,
        level: String,
        knownWords: [String]
    ) async throws -> StepContent {
        if let cached = state.contents[step.id] { return cached }
        let content = try await ClaudeLearn.step(
            step,
            learningLanguage: learningLanguage,
            nativeLanguage: nativeLanguage,
            level: level,
            knownWords: Array(knownWords.prefix(30)),
            mistakes: mistakeHints(for: step)
        )
        state.contents[step.id] = content
        save()
        return content
    }

    func markDone(_ step: PathStep, startedAt: Date? = nil, now: Date = Date()) {
        if step.id.hasPrefix(Self.fixPrefix) {
            let cutoff = startedAt ?? .distantFuture
            for index in state.mistakes.indices
            where state.mistakes[index].label == step.title && state.mistakes[index].date < cutoff {
                state.mistakes[index].resolved = true
            }
            state.contents[step.id] = nil
        } else {
            guard state.done[step.id] == nil else { return }
            state.done[step.id] = now
            state.finishedTitles.append(step.title)
            if state.finishedTitles.count > 60 {
                state.finishedTitles.removeFirst(state.finishedTitles.count - 60)
            }
            state.lastStepDay = Self.dayKey(now)
            if nextStep == nil {
                state.completedPaths = pathsDone + 1
                state.freeCheck = true
                state.finishCelebrated = nil
            }
        }
        save()
    }

    func log(_ mistakes: [AnswerCheck.Mistake], now: Date = Date()) {
        let entries = mistakes
            .filter { !$0.label.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { MistakeEntry(label: Self.cleanLabel($0.label), fix: $0.fix, date: now) }
        guard !entries.isEmpty else { return }
        state.mistakes.append(contentsOf: entries)
        if state.mistakes.count > 200 {
            state.mistakes.removeFirst(state.mistakes.count - 200)
        }
        save()
    }

    func weakTopics(now: Date = Date()) -> [WeakTopic] {
        let cutoff = now.addingTimeInterval(-30 * 24 * 3600)
        let open = state.mistakes.filter { !$0.resolved && $0.date >= cutoff }
        let grouped = Dictionary(grouping: open, by: \.label)
        return grouped
            .map { label, entries in
                WeakTopic(
                    label: label,
                    count: entries.count,
                    fixes: entries.sorted { $0.date > $1.date }.map(\.fix).filter { !$0.isEmpty }
                )
            }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }
    }

    func fixStep(for topic: WeakTopic) -> PathStep {
        PathStep(
            id: Self.fixPrefix + String(topic.label.lowercased().unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }),
            kind: .grammar,
            title: topic.label,
            goal: String(localized: "Fix the mistakes you keep making")
        )
    }

    private func mistakeHints(for step: PathStep) -> [String] {
        let open = state.mistakes.filter { !$0.resolved }
        let matching = step.id.hasPrefix(Self.fixPrefix) ? open.filter { $0.label == step.title } : open
        return Array(matching.suffix(6).map { $0.fix.isEmpty ? $0.label : "\($0.label): \($0.fix)" })
    }

    var topicTitles: [String] {
        var seen = Set<String>()
        let labels = weakTopics().map(\.label) + state.mistakes.reversed().map(\.label) + state.steps.map(\.title)
        return Array(labels.filter { seen.insert($0.lowercased()).inserted }.prefix(24))
    }

    var hasFreeCheck: Bool {
        state.freeCheck == true
    }

    func levelCheckDue(wordCount: Int, now: Date = Date()) -> Bool {
        if hasFreeCheck { return true }
        guard wordCount >= Self.levelCheckMinWords else { return false }
        guard let last = state.checks.last else { return true }
        return now.timeIntervalSince(last.date) >= Self.levelCheckInterval
    }

    func record(_ result: LevelResult) {
        state.checks.append(result)
        state.freeCheck = nil
        save()
    }

    static func estimateLevel(_ answers: [(level: String, correct: Bool)]) -> String {
        let order = ["A1", "A2", "B1", "B2", "C1", "C2"]
        var estimate = "A1"
        for level in order {
            let atLevel = answers.filter { $0.level == level }
            guard !atLevel.isEmpty else { continue }
            let right = atLevel.filter(\.correct).count
            if right == atLevel.count {
                estimate = level
            } else {
                if right > 0 { estimate = level }
                break
            }
        }
        return estimate
    }

    nonisolated static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func cleanLabel(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return trimmed }
        return first.uppercased() + trimmed.dropFirst()
    }

    static func showsOnHome(hasPath: Bool, online: Bool) -> Bool {
        hasPath || online
    }

    static func knownWords(from words: [StoredWord], language: String) -> [String] {
        words
            .filter { $0.fromLanguage == language }
            .sorted { $0.dateAdded > $1.dateAdded }
            .map(\.word)
    }
}
