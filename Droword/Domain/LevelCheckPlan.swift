import Foundation

struct LevelCheckPlan {
    static let levels = ["A1", "A2", "B1", "B2", "C1", "C2"]
    static let blockSize = 3
    static let passMark = 2

    private let bank: [String: [LevelCheckQuestion]]
    private(set) var level: String
    private(set) var block: [LevelCheckQuestion]
    private(set) var position = 0
    private(set) var answers: [(level: String, correct: Bool)] = []
    private(set) var passed: Set<String> = []
    private(set) var failed: Set<String> = []
    private(set) var isFinished = false

    init(questions: [LevelCheckQuestion], startLevel: String) {
        var grouped: [String: [LevelCheckQuestion]] = [:]
        for question in questions where Self.levels.contains(question.level) {
            grouped[question.level, default: []].append(question)
        }
        bank = grouped.mapValues { Array($0.prefix(Self.blockSize)) }
        let start = Self.levels.contains(startLevel) ? startLevel : "A1"
        let first = bank[start] != nil ? start : Self.levels.first { grouped[$0] != nil } ?? start
        level = first
        block = bank[first] ?? []
        isFinished = block.isEmpty
    }

    var current: LevelCheckQuestion? {
        isFinished || position >= block.count ? nil : block[position]
    }

    var total: Int {
        answers.count + (isFinished ? 0 : block.count - position)
    }

    var correctCount: Int {
        answers.filter(\.correct).count
    }

    mutating func answer(_ picked: String) {
        guard let question = current else { return }
        answers.append((level: question.level, correct: picked == question.answer))
        position += 1
        guard position >= block.count else { return }

        let right = answers.suffix(block.count).filter(\.correct).count
        let index = Self.levels.firstIndex(of: level) ?? 0
        let next: Int
        if right >= Self.passMark {
            passed.insert(level)
            next = index + 1
        } else {
            failed.insert(level)
            next = index - 1
        }
        guard Self.levels.indices.contains(next) else {
            isFinished = true
            return
        }
        let nextLevel = Self.levels[next]
        guard !passed.contains(nextLevel), !failed.contains(nextLevel),
              let nextBlock = bank[nextLevel], !nextBlock.isEmpty else {
            isFinished = true
            return
        }
        level = nextLevel
        block = nextBlock
        position = 0
    }

    var estimate: String {
        let lowestFailed = failed.compactMap { Self.levels.firstIndex(of: $0) }.min() ?? Self.levels.count
        let best = passed
            .compactMap { Self.levels.firstIndex(of: $0) }
            .filter { $0 < lowestFailed }
            .max()
        return best.map { Self.levels[$0] } ?? "A1"
    }
}
