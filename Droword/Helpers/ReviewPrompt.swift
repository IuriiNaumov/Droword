import Foundation

enum ReviewPrompt {
    static let wordThreshold = 10

    static func isDue(wordCount: Int, hasRequested: Bool) -> Bool {
        !hasRequested && wordCount >= wordThreshold
    }
}
