import Foundation

enum ShareRouting {
    static let maxWordLength = 80

    static func shouldExtractPassage(_ text: String) -> Bool {
        if text.count > maxWordLength { return true }
        let lines = text.components(separatedBy: .newlines).filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if lines.count >= 2 { return true }
        let words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        return words.count >= 6
    }

    static func firstUsableToken(from text: String) -> String {
        let firstLine = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? text

        if firstLine.count <= maxWordLength {
            return firstLine
        }

        return firstLine
            .components(separatedBy: .whitespacesAndNewlines)
            .first { !$0.isEmpty } ?? String(firstLine.prefix(maxWordLength))
    }

    static func addURL(word: String) -> URL? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#")
        guard let encoded = word.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "droword://add?word=\(encoded)")
    }

    static let extractURL = URL(string: "droword://extract")
    static let scanURL = URL(string: "droword://scan")
}
