import Foundation
@testable import Droword

enum TestWords {
    static let language = "Testish"
    static let native = "Русский"

    static func make(
        _ word: String,
        translation: String? = "перевод",
        language: String = TestWords.language,
        introduced: Bool = false,
        repetitions: Int = 0,
        intervalDays: Int = 0,
        lapses: Int = 0,
        dueDate: Date? = nil,
        dateAdded: Date = Date()
    ) -> StoredWord {
        StoredWord(
            word: word,
            type: "noun",
            translation: translation,
            example: "Una frase con \(word).",
            dateAdded: dateAdded,
            fromLanguage: language,
            toLanguage: native,
            intervalDays: intervalDays,
            repetitions: repetitions,
            lapses: lapses,
            dueDate: dueDate,
            introduced: introduced
        )
    }

    static func isolatedDefaults() -> UserDefaults {
        let name = "droword.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    static func date(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text) ?? Date()
    }
}
