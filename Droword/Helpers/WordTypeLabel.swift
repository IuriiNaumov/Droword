import Foundation

enum WordTypeLabel {
    static func display(_ type: String) -> String {
        let trimmed = type.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed.lowercased() {
        case "noun": return String(localized: "noun")
        case "verb": return String(localized: "verb")
        case "adjective", "adj": return String(localized: "adjective")
        case "adverb", "adv": return String(localized: "adverb")
        case "phrase": return String(localized: "phrase")
        case "expression": return String(localized: "expression")
        case "idiom": return String(localized: "idiom")
        case "pronoun": return String(localized: "pronoun")
        case "preposition": return String(localized: "preposition")
        case "conjunction": return String(localized: "conjunction")
        case "interjection": return String(localized: "interjection")
        case "article": return String(localized: "article")
        case "numeral", "number": return String(localized: "numeral")
        case "phrasal verb": return String(localized: "phrasal verb")
        default: return trimmed
        }
    }
}
