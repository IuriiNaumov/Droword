import Foundation

struct SharedWordPayload: Codable, Equatable, Identifiable {
    var w: String
    var t: String?
    var y: String?
    var e: String?
    var x: String?
    var p: String?
    var f: String
    var n: String
    var fm: [String]?

    var id: String { "\(f)|\(w)" }

    init(word: StoredWord) {
        w = word.word
        t = word.translation.nonEmpty
        y = word.type.nonEmpty
        e = word.example.nonEmpty
        x = word.explanation.nonEmpty
        p = word.transcription.nonEmpty
        f = word.fromLanguage
        n = word.toLanguage
        fm = word.forms.isEmpty ? nil : word.forms
    }

    func storedWord() -> StoredWord {
        StoredWord(
            word: w,
            type: y ?? "",
            translation: t,
            example: e,
            explanation: x,
            transcription: p,
            fromLanguage: f,
            toLanguage: n,
            needsEnrichment: t == nil || e == nil,
            forms: fm ?? [],
            formsResolved: fm != nil
        )
    }
}

struct SharedWordListPayload: Codable, Equatable, Identifiable {
    var f: String
    var n: String
    var ws: [SharedWordPayload.Item]

    var id: String { "\(f)|" + ws.map(\.w).joined(separator: "|") }

    var words: [SharedWordPayload] {
        ws.map { $0.payload(from: f, to: n) }
    }
}

extension SharedWordPayload {
    struct Item: Codable, Equatable {
        var w: String
        var t: String?
        var y: String?
        var e: String?
        var p: String?

        func payload(from: String, to: String) -> SharedWordPayload {
            SharedWordPayload(word: StoredWord(
                word: w,
                type: y ?? "",
                translation: t,
                example: e,
                transcription: p,
                fromLanguage: from,
                toLanguage: to
            ))
        }
    }
}

enum SharedWordLink {
    static let host = "droword-api.droword.workers.dev"
    static let pathPrefix = "/w/"
    static let listPathPrefix = "/l/"
    static let maxListWords = 20

    static func url(for word: StoredWord, compact: Bool = false) -> URL? {
        var payload = SharedWordPayload(word: word)
        if compact {
            payload.e = nil
            payload.x = nil
            payload.fm = nil
        }
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        return URL(string: "https://\(host)\(pathPrefix)\(encode(data))")
    }

    static func listURL(for words: [StoredWord]) -> URL? {
        guard let first = words.first else { return nil }
        let items = words
            .filter { $0.fromLanguage == first.fromLanguage }
            .prefix(maxListWords)
            .map { word in
                let payload = SharedWordPayload(word: word)
                return SharedWordPayload.Item(w: payload.w, t: payload.t, y: payload.y, e: payload.e, p: payload.p)
            }
        let list = SharedWordListPayload(f: first.fromLanguage, n: first.toLanguage, ws: Array(items))
        guard let data = try? JSONEncoder().encode(list) else { return nil }
        return URL(string: "https://\(host)\(listPathPrefix)\(encode(data))")
    }

    static func listPayload(from url: URL) -> SharedWordListPayload? {
        let token: String
        if url.scheme == "https", url.host == host, url.path.hasPrefix(listPathPrefix) {
            token = String(url.path.dropFirst(listPathPrefix.count))
        } else if url.scheme == "droword", url.host == "list" {
            token = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        } else {
            return nil
        }
        guard let data = decode(token),
              var list = try? JSONDecoder().decode(SharedWordListPayload.self, from: data) else { return nil }
        list.ws = Array(list.ws.filter {
            let word = $0.w.trimmingCharacters(in: .whitespacesAndNewlines)
            return !word.isEmpty && word.count <= 80
        }.prefix(maxListWords))
        return list.ws.isEmpty ? nil : list
    }

    private static func encode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func decode(_ token: String) -> Data? {
        var base64 = token
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        return Data(base64Encoded: base64)
    }

    static func payload(from url: URL) -> SharedWordPayload? {
        let token: String
        if url.scheme == "https", url.host == host, url.path.hasPrefix(pathPrefix) {
            token = String(url.path.dropFirst(pathPrefix.count))
        } else if url.scheme == "droword", url.host == "word" {
            token = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        } else {
            return nil
        }
        guard let data = decode(token),
              let payload = try? JSONDecoder().decode(SharedWordPayload.self, from: data),
              !payload.w.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              payload.w.count <= 80 else { return nil }
        return payload
    }
}

private extension Optional where Wrapped == String {
    var nonEmpty: String? {
        guard let value = self?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

private extension String {
    var nonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
