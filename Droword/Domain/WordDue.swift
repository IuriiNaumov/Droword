import Foundation

enum WordDue {
    static func isDue(introduced: Bool, dueDate: Date?, now: Date = Date()) -> Bool {
        guard introduced, let due = dueDate else { return false }
        return due <= now
    }

    static func isInLanguage(_ wordLanguage: String?, learning: String?) -> Bool {
        guard let learning, !learning.isEmpty, let wordLanguage, !wordLanguage.isEmpty else { return true }
        return wordLanguage == learning
    }

    static func isUpcoming(introduced: Bool, dueDate: Date?, now: Date = Date()) -> Bool {
        guard introduced, let due = dueDate else { return false }
        return due > now
    }
}
