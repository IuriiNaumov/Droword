import Foundation
import SwiftUI
import Combine

@MainActor
final class SuggestedWordsStore: ObservableObject {
    @Published var suggestedWords: [SuggestedWord] = [] {
        didSet { saveToDisk() }
    }
    @Published var topic: String? = nil {
        didSet { saveToDisk() }
    }
    @Published var language: String? = nil {
        didSet { saveToDisk() }
    }
    @Published var isLoading = false
    @Published var lastError: String? = nil

    private static let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("suggestedWords.json")
    }()

    init() {
        loadFromDisk()
    }

    func fetchSuggestions(basedOn words: [StoredWord], languageStore: LanguageStore) async {
        guard !words.isEmpty else { return }
        guard NetworkMonitor.shared.isConnected else {
            isLoading = false
            lastError = nil
            return
        }
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let currentLanguage = languageStore.learningLanguage
            let relevantWords = words
                .filter { $0.fromLanguage == currentLanguage }
                .sorted { $0.dateAdded > $1.dateAdded }
                .prefix(50)

            guard !relevantWords.isEmpty else { return }

            let baseWords = relevantWords.map { $0.word }
            let allWords = words
                .filter { $0.fromLanguage == currentLanguage }
                .map { $0.word.lowercased() }
            let result = try await fetchSuggestionsWithTopic(
                words: baseWords,
                exclude: allWords,
                languageStore: languageStore,
                preferredTopics: LearningProfileStore.shared.preferredTopicLabels,
                learningGoal: LearningProfileStore.shared.goal.localizedTitle
            )
            self.language = currentLanguage
            self.topic = result.topic
            self.suggestedWords = result.suggestions
            if !result.suggestions.isEmpty {
                Haptics.suggestionsArrived()
            }
        } catch let error as APIError {
            lastError = error.errorDescription
        } catch {
            if !NetworkMonitor.shared.isConnected {
                lastError = String(localized: "No internet connection")
            } else {
                lastError = String(localized: "Couldn't load suggestions. Try again later.")
            }
        }
    }

    static let visibleLimit = 3

    func words(for learningLanguage: String) -> [SuggestedWord] {
        guard language == learningLanguage else { return [] }
        return Array(suggestedWords.prefix(Self.visibleLimit))
    }

    func hasContent(for learningLanguage: String) -> Bool {
        isLoading || lastError != nil || !words(for: learningLanguage).isEmpty
    }

    func accept(_ word: SuggestedWord, store: WordsStore, languageStore: LanguageStore) async {
        guard language == languageStore.learningLanguage else {
            suggestedWords.removeAll { $0.id == word.id }
            return
        }
        if word.hasFullCard {
            store.add(storedWord(from: word, languageStore: languageStore))
            suggestedWords.removeAll { $0.id == word.id }
            return
        }

        do {
            let result = try await translateWithClaude(word: word.word, languageStore: languageStore)
            let example = result.example
            let stored = StoredWord(
                word: word.word.displayCapitalized,
                type: result.type,
                translation: result.translation,
                example: example,
                explanation: result.explanation,
                breakdown: result.breakdown,
                transcription: result.transcription,
                comment: nil,
                tag: "Suggested",
                fromLanguage: languageStore.learningLanguage,
                toLanguage: languageStore.nativeLanguage,
                needsEnrichment: false,
                examples: example.isEmpty ? [] : [example],
                collocations: result.collocations ?? [],
                synonyms: result.synonyms ?? [],
                antonyms: result.antonyms ?? [],
                mnemonic: result.mnemonic,
                forms: result.forms ?? [],
                formsResolved: result.forms != nil
            )
            store.add(stored)
        } catch {
            store.add(storedWord(from: word, languageStore: languageStore))
        }
        suggestedWords.removeAll { $0.id == word.id }
    }

    private func storedWord(from word: SuggestedWord, languageStore: LanguageStore) -> StoredWord {
        let example = word.example
        return StoredWord(
            word: word.word.displayCapitalized,
            type: word.type ?? "",
            translation: word.translation.displayCapitalized,
            example: example,
            explanation: word.explanation,
            breakdown: word.breakdown,
            transcription: word.transcription,
            comment: nil,
            tag: "Suggested",
            fromLanguage: languageStore.learningLanguage,
            toLanguage: languageStore.nativeLanguage,
            needsEnrichment: false,
            examples: example.map { [$0] } ?? [],
            collocations: word.collocations,
            synonyms: word.synonyms,
            antonyms: word.antonyms,
            mnemonic: word.mnemonic,
            forms: word.forms,
            formsResolved: !word.forms.isEmpty
        )
    }

    func skip(_ suggestion: SuggestedWord) {
        suggestedWords.removeAll { $0.id == suggestion.id }
    }

    private struct DiskData: Codable {
        let topic: String?
        let words: [SuggestedWord]
        var language: String? = nil
    }

    private func saveToDisk() {
        let data = DiskData(topic: topic, words: suggestedWords, language: language)
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: Self.fileURL, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ Failed to save suggested words: \(error)")
            #endif
        }
    }

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: Self.fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: Self.fileURL)
            let decoded = try JSONDecoder().decode(DiskData.self, from: data)
            self.suggestedWords = decoded.words
            self.topic = decoded.topic
            self.language = decoded.language
        } catch {
            #if DEBUG
            print("⚠️ Failed to load suggested words: \(error)")
            #endif
        }
    }
}
