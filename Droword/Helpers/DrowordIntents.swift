import AppIntents
import CoreSpotlight
import UIKit

struct AddWordIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a word"
    static let description = IntentDescription("Open Droword with a new word ready to save.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Word", requestValueDialog: "Which word do you want to add?")
    var word: String

    @MainActor
    func perform() async throws -> some IntentResult {
        var components = URLComponents()
        components.scheme = "droword"
        components.host = "add"
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            components.queryItems = [URLQueryItem(name: "word", value: trimmed)]
        }
        if let url = components.url {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

struct StartLessonIntent: AppIntent {
    static let title: LocalizedStringResource = "Start today's lesson"
    static let description = IntentDescription("Open Droword and start your daily lesson.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = URL(string: "droword://open") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

struct ScanPageIntent: AppIntent {
    static let title: LocalizedStringResource = "Scan a page"
    static let description = IntentDescription("Open the camera in Droword to pull words from a page.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = URL(string: "droword://scan") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

struct DrowordShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddWordIntent(),
            phrases: [
                "Add a word to \(.applicationName)",
                "Save a word in \(.applicationName)",
                "New word in \(.applicationName)"
            ],
            shortTitle: "Add a word",
            systemImageName: "plus"
        )
        AppShortcut(
            intent: StartLessonIntent(),
            phrases: [
                "Start my \(.applicationName) lesson",
                "Practice words in \(.applicationName)"
            ],
            shortTitle: "Today's lesson",
            systemImageName: "bolt.fill"
        )
        AppShortcut(
            intent: ScanPageIntent(),
            phrases: [
                "Scan a page with \(.applicationName)"
            ],
            shortTitle: "Scan a page",
            systemImageName: "text.viewfinder"
        )
    }
}

enum SpotlightIndexer {
    static let domain = "com.droword.words"
    private static var lastSignature: Int?

    static func update(words: [StoredWord]) {
        var hasher = Hasher()
        for word in words {
            hasher.combine(word.id)
            hasher.combine(word.word)
            hasher.combine(word.translation)
        }
        let signature = hasher.finalize()
        guard signature != lastSignature else { return }
        lastSignature = signature

        let items = words.map { word -> CSSearchableItem in
            let attributes = CSSearchableItemAttributeSet(contentType: .text)
            attributes.title = word.word
            attributes.contentDescription = [word.translation, word.example]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            attributes.keywords = [word.word, word.translation ?? ""].filter { !$0.isEmpty }
            return CSSearchableItem(uniqueIdentifier: word.id.uuidString, domainIdentifier: domain, attributeSet: attributes)
        }
        let index = CSSearchableIndex.default()
        index.deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in
            guard !items.isEmpty else { return }
            index.indexSearchableItems(items) { _ in }
        }
    }

    static func headword(for activity: NSUserActivity, in words: [StoredWord]) -> String? {
        guard let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return nil }
        return words.first { $0.id.uuidString == id }?.word
    }
}
