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
        (["calm", "relaxed", "soothing", "peaceful", "steady", "measured", "balanced"], "Calm"),
        (["gentle", "soft", "sincere", "tender", "breathy"], "Gentle"),
        (["bright", "youthful", "fresh", "light", "cute"], "Bright"),
        (["confident", "authoritative", "reliable", "mature", "serious"], "Confident"),
        (["cheerful", "upbeat", "positive", "joyful", "optimistic", "playful", "excited"], "Cheerful"),
        (["deep", "rich", "resonant"], "Deep"),
        (["casual", "conversational", "easygoing", "laid-back", "natural"], "Casual"),
        (["lively", "animated", "energetic", "expressive", "engaging", "enthusiastic", "versatile"], "Lively"),
        (["professional", "formal", "polished"], "Professional")
    ]
    private static let plain: Set<String> = ["clear", "crisp", "articulate", "well-rounded", "neutral"]

    static func describe(_ traits: [String]) -> String? {
        let keys = traits.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        var labels: [String] = []
        for key in keys {
            guard let group = groups.first(where: { $0.words.contains(key) }) else { continue }
            let label = String(localized: group.label)
            if !labels.contains(label) { labels.append(label) }
            if labels.count == 2 { break }
        }
        if labels.count < 2, keys.contains(where: plain.contains) {
            labels.append(String(localized: "Clear"))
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
