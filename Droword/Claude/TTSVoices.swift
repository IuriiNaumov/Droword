import Foundation

struct TTSVoice: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let gender: String

    var isMale: Bool { gender == "male" }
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
