import Foundation

struct TTSVoice: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let gender: String
    var traits: [String]? = nil

    var isMale: Bool { gender == "male" }

    var character: String {
        VoiceCharacter.describe(traits ?? []) ?? String(localized: "Native accent")
    }
}

enum VoiceCharacter {
    private static let groups: [(words: Set<String>, label: String.LocalizationValue)] = [
        (["warm", "caring", "heartfelt"], "Warm"),
        (["friendly", "pleasant", "polite", "approachable", "kind"], "Friendly"),
        (["calm", "relaxed", "soothing", "peaceful", "steady"], "Calm"),
        (["gentle", "soft", "sincere", "tender"], "Gentle"),
        (["bright", "youthful", "fresh", "light"], "Bright"),
        (["clear", "crisp", "articulate", "well-rounded"], "Clear"),
        (["confident", "authoritative", "reliable", "mature", "serious"], "Confident"),
        (["cheerful", "upbeat", "positive", "joyful", "optimistic"], "Cheerful"),
        (["deep", "rich", "resonant"], "Deep"),
        (["casual", "conversational", "easygoing", "laid-back"], "Casual"),
        (["lively", "animated", "energetic", "expressive", "engaging", "enthusiastic"], "Lively"),
        (["professional", "formal", "polished"], "Professional")
    ]

    static func describe(_ traits: [String]) -> String? {
        var labels: [String] = []
        for trait in traits {
            let key = trait.lowercased().trimmingCharacters(in: .whitespaces)
            guard let group = groups.first(where: { $0.words.contains(key) }) else { continue }
            let label = String(localized: group.label)
            if !labels.contains(label) { labels.append(label) }
            if labels.count == 2 { break }
        }
        return labels.isEmpty ? nil : labels.joined(separator: " · ")
    }
}

struct TTSVoiceList: Codable {
    let voices: [TTSVoice]
    let female: String?
    let male: String?
}

@MainActor
enum TTSVoices {
    private static var cache: [String: TTSVoiceList] = [:]
    static let maleLegacyKeys: Set<String> = ["verse", "sage", "ash", "echo", "onyx", "ballad"]

    static func cached(language: String) -> TTSVoiceList? {
        cache[language]
    }

    static func fetch(language: String) async throws -> TTSVoiceList {
        if let hit = cache[language], !hit.voices.isEmpty { return hit }
        let request = try APIClient.makeRequest(endpoint: "voices", body: ["language": language])
        let (data, response) = try await APIClient.perform(request)
        let body = try APIClient.validateResponse(data, response)
        let list = try JSONDecoder().decode(TTSVoiceList.self, from: body)
        if !list.voices.isEmpty { cache[language] = list }
        return list
    }

    static func selectedID(stored: String, in list: TTSVoiceList) -> String {
        if list.voices.contains(where: { $0.id == stored }) { return stored }
        let fallback = maleLegacyKeys.contains(stored) ? list.male : list.female
        return fallback ?? list.voices.first?.id ?? stored
    }
}
