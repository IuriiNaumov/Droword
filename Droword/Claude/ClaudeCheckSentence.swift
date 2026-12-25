import Foundation

struct SentenceCheck: Codable, Equatable {
    let usesWord: Bool
    let ok: Bool
    let corrected: String
    let note: String

    var passed: Bool { usesWord && ok }
}

enum ClaudeCheckSentence {
    static func check(
        word: String,
        translation: String?,
        sentence: String,
        learningLanguage: String,
        nativeLanguage: String
    ) async throws -> SentenceCheck {
        let request = try APIClient.makeRequest(endpoint: "check-sentence", body: [
            "word": word,
            "translation": translation ?? "",
            "sentence": sentence,
            "learningLanguage": learningLanguage,
            "nativeLanguage": nativeLanguage
        ])
        let (data, response) = try await APIClient.perform(request)
        let body = try APIClient.validateResponse(data, response)
        return try JSONDecoder().decode(SentenceCheck.self, from: body)
    }
}
