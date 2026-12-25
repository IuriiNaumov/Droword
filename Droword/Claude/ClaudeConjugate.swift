import Foundation

struct ConjugationTense: Codable, Equatable, Hashable {
    struct Row: Codable, Equatable, Hashable {
        let person: String
        let form: String
    }

    let name: String
    var original: String = ""
    let rows: [Row]
}

struct ConjugationResult: Codable, Equatable {
    let isVerb: Bool
    let tenses: [ConjugationTense]
}

enum ClaudeConjugate {
    static func fetch(
        word: String,
        translation: String?,
        learningLanguage: String,
        nativeLanguage: String,
        level: String
    ) async throws -> ConjugationResult {
        let request = try APIClient.makeRequest(endpoint: "conjugate", body: [
            "word": word,
            "translation": translation ?? "",
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage,
            "level": level
        ])
        let (data, response) = try await APIClient.perform(request)
        let body = try APIClient.validateResponse(data, response)
        return try JSONDecoder().decode(ConjugationResult.self, from: body)
    }
}

enum VerbDetector {
    private static let markers: [String] = [
        "verb", "глагол", "дієслово", "verbo", "verbe", "動詞", "동사", "فعل", "动词",
        "fiil", "ρήμα", "werkwoord", "czasownik", "verbi", "động từ", "kata kerja",
        "คำกริยา", "פועל", "sloveso", "ige", "क्रिया"
    ]

    static func isVerb(type: String?) -> Bool {
        guard let type = type?.lowercased(), !type.isEmpty else { return false }
        if type.contains("adverb") || type.contains("наречие") || type.contains("adverbe") || type.contains("adverbio") {
            return false
        }
        return markers.contains { type.contains($0) }
    }
}
