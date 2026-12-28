import Foundation

struct PathStep: Codable, Equatable, Hashable, Identifiable {
    enum Kind: String, Codable {
        case grammar
        case phrases
        case listening
        case speaking
    }

    let id: String
    let kind: Kind
    let title: String
    let goal: String

    private static let scriptHints = [
        "alphabet", "letter", "cyrillic", "hiragana", "katakana", "kana", "hangul", "script",
        "алфавит", "букв", "кириллиц", "хираган", "катакан", "хангыл", "иероглиф",
        "buchstab", "letra", "lettre", "letter", "alfabet", "abecedario", "lettera",
        "ひらがな", "カタカナ", "字母", "한글", "글자", "حروف", "अक्षर"
    ]

    var teachesScript: Bool {
        guard kind == .grammar else { return false }
        let text = title.lowercased()
        return Self.scriptHints.contains { text.contains($0) }
    }

    init(id: String, kind: Kind, title: String, goal: String) {
        self.id = id
        self.kind = kind
        self.title = title
        self.goal = goal
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        kind = (try? container.decode(Kind.self, forKey: .kind)) ?? .grammar
        title = try container.decode(String.self, forKey: .title)
        goal = (try? container.decode(String.self, forKey: .goal)) ?? ""
    }
}

struct StepContent: Codable, Equatable {
    struct Example: Codable, Equatable, Hashable {
        let text: String
        var reading: String? = nil
        let translation: String
    }

    struct Line: Codable, Equatable, Hashable {
        let speaker: String
        let text: String
        var reading: String? = nil
        let translation: String
    }

    struct Exercise: Codable, Equatable, Hashable {
        enum Kind: String, Codable {
            case choice
            case order
            case type
        }

        let type: Kind
        let prompt: String
        let options: [String]
        let answer: String
        let why: String
    }

    struct NewWord: Codable, Equatable, Hashable {
        let word: String
        var reading: String? = nil
        let translation: String
    }

    let explanation: String
    let examples: [Example]
    let dialog: [Line]
    let exercises: [Exercise]
    let words: [NewWord]
    let question: String
    var questionReading: String? = nil
    let questionHint: String
}

struct AnswerCheck: Codable, Equatable {
    struct Mistake: Codable, Equatable, Hashable {
        let label: String
        let fix: String
    }

    let ok: Bool
    let corrected: String
    let note: String
    let mistakes: [Mistake]
}

struct LevelCheckQuestion: Codable, Equatable, Hashable {
    let level: String
    let prompt: String
    let options: [String]
    let answer: String
}

enum ClaudeLearn {
    private struct PathResponse: Decodable {
        let steps: [PathStep]
    }

    private struct LevelCheckResponse: Decodable {
        let questions: [LevelCheckQuestion]
    }

    private static func post<T: Decodable>(_ endpoint: String, _ body: [String: Any], as type: T.Type, timeout: TimeInterval = 15) async throws -> T {
        let request = try APIClient.makeRequest(endpoint: endpoint, body: body, timeout: timeout)
        let (data, response) = try await APIClient.perform(request)
        let payload = try APIClient.validateResponse(data, response)
        return try JSONDecoder().decode(T.self, from: payload)
    }

    static func path(
        learningLanguage: String,
        nativeLanguage: String,
        level: String,
        knownWords: [String],
        doneTitles: [String]
    ) async throws -> [PathStep] {
        try await post("path", [
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage,
            "level": level,
            "knownWords": knownWords,
            "doneTitles": doneTitles
        ], as: PathResponse.self).steps
    }

    static func step(
        _ step: PathStep,
        learningLanguage: String,
        nativeLanguage: String,
        level: String,
        knownWords: [String],
        mistakes: [String]
    ) async throws -> StepContent {
        try await post("step", [
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage,
            "level": level,
            "title": step.title,
            "goal": step.goal,
            "kind": step.kind.rawValue,
            "knownWords": knownWords,
            "mistakes": mistakes
        ], as: StepContent.self)
    }

    static func checkAnswer(
        question: String,
        answer: String,
        learningLanguage: String,
        nativeLanguage: String,
        level: String,
        topics: [String]
    ) async throws -> AnswerCheck {
        try await post("check-answer", [
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage,
            "level": level,
            "question": question,
            "answer": answer,
            "topics": topics
        ], as: AnswerCheck.self)
    }

    static func levelCheck(learningLanguage: String, nativeLanguage: String) async throws -> [LevelCheckQuestion] {
        try await post("level-check", [
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage
        ], as: LevelCheckResponse.self, timeout: 90).questions
    }
}
