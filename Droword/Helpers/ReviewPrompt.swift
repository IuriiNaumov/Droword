import Foundation

enum ReviewPrompt {
    static let wordThresholds = [10, 40]

    static func isDue(wordCount: Int, asks: Int, hasRequested: Bool) -> Bool {
        guard !hasRequested, asks < wordThresholds.count else { return false }
        return wordCount >= wordThresholds[asks]
    }
}
