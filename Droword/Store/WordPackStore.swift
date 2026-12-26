import Foundation
import Combine

@MainActor
final class WordPackStore: ObservableObject {
    static let shared = WordPackStore()

    @Published private(set) var loading: Set<String> = []
    @Published private(set) var failed: Set<String> = []
    @Published private(set) var revision = 0

    private var memory: [String: [StarterWord]] = [:]

    private static let directory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("WordPacks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static func key(pack: String, learning: String, native: String) -> String {
        "\(pack)|\(learning)|\(native)"
    }

    private static func fileURL(for key: String) -> URL {
        let name = Data(key.utf8).base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
        return directory.appendingPathComponent("\(name).json")
    }

    func cached(pack: String, learning: String, native: String) -> [StarterWord]? {
        let key = Self.key(pack: pack, learning: learning, native: native)
        if let words = memory[key] { return words }
        guard let data = try? Data(contentsOf: Self.fileURL(for: key)),
              let words = try? JSONDecoder().decode([StarterWord].self, from: data),
              !words.isEmpty else { return nil }
        memory[key] = words
        return words
    }

    func isLoading(pack: String, learning: String, native: String) -> Bool {
        loading.contains(Self.key(pack: pack, learning: learning, native: native))
    }

    func hasFailed(pack: String, learning: String, native: String) -> Bool {
        failed.contains(Self.key(pack: pack, learning: learning, native: native))
    }

    func store(_ words: [StarterWord], pack: String, learning: String, native: String) {
        let key = Self.key(pack: pack, learning: learning, native: native)
        memory[key] = words
        if let data = try? JSONEncoder().encode(words) {
            try? data.write(to: Self.fileURL(for: key), options: .atomic)
        }
        revision += 1
    }

    func load(pack: String, learning: String, native: String) async {
        let key = Self.key(pack: pack, learning: learning, native: native)
        guard cached(pack: pack, learning: learning, native: native) == nil,
              !loading.contains(key),
              NetworkMonitor.shared.isConnected else { return }
        loading.insert(key)
        failed.remove(key)
        defer { loading.remove(key) }
        do {
            let words = try await Self.fetch(pack: pack, learning: learning, native: native)
            guard !words.isEmpty else {
                failed.insert(key)
                return
            }
            store(words, pack: pack, learning: learning, native: native)
        } catch {
            failed.insert(key)
        }
    }

    func prefetchAll(learning: String, native: String) async {
        for pack in WordPacksData.allPacks {
            await load(pack: pack.id, learning: learning, native: native)
        }
    }

    private struct Response: Decodable {
        struct Card: Decodable {
            let word: String
            let translation: String
            let type: String?
            let transcription: String?
            let example: String?
            let explanation: String?
            let collocations: [String]?
            let synonyms: [String]?
            let antonyms: [String]?
            let forms: [String]?
        }
        let cards: [Card]
    }

    private static func fetch(pack: String, learning: String, native: String) async throws -> [StarterWord] {
        var request = try APIClient.makeRequest(endpoint: "pack", body: [
            "pack": pack,
            "learningLanguage": learning,
            "nativeLanguage": native
        ])
        request.timeoutInterval = 90
        let (data, response) = try await APIClient.perform(request)
        let payload = try APIClient.validateResponse(data, response)
        let decoded = try JSONDecoder().decode(Response.self, from: payload)
        return decoded.cards.map { card in
            StarterWord(
                word: card.word,
                translation: card.translation,
                type: card.type ?? "",
                transcription: card.transcription,
                example: card.example?.nilIfBlank,
                explanation: card.explanation?.nilIfBlank,
                collocations: card.collocations ?? [],
                synonyms: card.synonyms ?? [],
                antonyms: card.antonyms ?? [],
                forms: card.forms ?? []
            )
        }
    }
}

private extension String {
    var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
