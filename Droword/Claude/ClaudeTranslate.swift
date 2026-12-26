import Foundation

struct TranslationResult: Codable {
    let translation: String
    let example: String
    let type: String
    let explanation: String?
    let breakdown: String?
    let transcription: String?
    let examples: [String]?
    let collocations: [String]?
    let synonyms: [String]?
    let antonyms: [String]?
    let mnemonic: String?
    let forms: [String]?
    let detectedLanguage: String?
}

@MainActor
func translateWithClaude(
    word: String,
    languageStore: LanguageStore
) async throws -> TranslationResult {
    try await translateWithClaude(
        word: word,
        learningLanguage: languageStore.learningLanguage,
        nativeLanguage: languageStore.nativeLanguage,
        level: languageStore.learningLevel
    )
}

func translateWithClaude(
    word: String,
    learningLanguage: String,
    nativeLanguage: String,
    level: String
) async throws -> TranslationResult {
    let body: [String: Any] = [
        "word": word,
        "learningLanguage": learningLanguage,
        "nativeLanguage": nativeLanguage,
        "level": level
    ]

    let request = try APIClient.makeRequest(endpoint: "translate", body: body)
    let (data, response) = try await APIClient.perform(request)
    let validated = try APIClient.validateResponse(data, response)
    let result = try JSONDecoder().decode(TranslationResult.self, from: validated)
    return TranslationResult(
        translation: result.translation.displayCapitalized,
        example: result.example,
        type: result.type,
        explanation: result.explanation,
        breakdown: result.breakdown,
        transcription: result.transcription,
        examples: result.examples,
        collocations: result.collocations,
        synonyms: result.synonyms,
        antonyms: result.antonyms,
        mnemonic: result.mnemonic,
        forms: result.forms.map {
            HighlightedExample.relevantForms(
                $0,
                headword: word,
                texts: [result.example] + (result.collocations ?? [])
            )
        },
        detectedLanguage: result.detectedLanguage
    )
}

struct WordFormsResult: Codable {
    let forms: [String]
}

@MainActor
func fetchWordForms(
    word: String,
    sentences: [String],
    learningLanguage: String
) async throws -> [String] {
    let body: [String: Any] = [
        "word": word,
        "sentences": sentences,
        "learningLanguage": learningLanguage
    ]
    let request = try APIClient.makeRequest(endpoint: "forms", body: body)
    let (data, response) = try await APIClient.perform(request)
    let validated = try APIClient.validateResponse(data, response)
    let result = try JSONDecoder().decode(WordFormsResult.self, from: validated)
    return HighlightedExample.relevantForms(result.forms, headword: word, texts: sentences)
}
