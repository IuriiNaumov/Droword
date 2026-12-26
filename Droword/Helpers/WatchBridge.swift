import Foundation
import WatchConnectivity

final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()

    static let cardsKey = "cards"
    static let gradesKey = "grades"
    static let maxCards = 20

    private var lastSignature = ""

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    @MainActor
    func push(words: [StoredWord], language: String, now: Date = Date()) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }

        let due = Self.dueWords(words, language: language, now: now)
        let cards = Self.cards(for: due)
        let signature = cards.map { $0["id"] ?? "" }.joined(separator: ",") + "|\(due.count)"
        guard signature != lastSignature else { return }
        lastSignature = signature
        try? session.updateApplicationContext([
            Self.cardsKey: cards,
            "dueCount": due.count,
            "language": language,
            "sentAt": now.timeIntervalSince1970
        ])
    }

    static func dueWords(_ words: [StoredWord], language: String, now: Date) -> [StoredWord] {
        words
            .filter {
                $0.fromLanguage == language
                    && !($0.translation ?? "").isEmpty
                    && WordDue.isDue(introduced: $0.introduced, dueDate: $0.dueDate, now: now)
            }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
    }

    static func cards(for due: [StoredWord]) -> [[String: String]] {
        due.prefix(maxCards).map { word in
            var card = ["id": word.id.uuidString, "w": word.word, "t": word.translation ?? ""]
            if let transcription = word.transcription, !transcription.isEmpty {
                card["p"] = transcription
            }
            return card
        }
    }

    static func entries(fromGrades grades: [[String: Any]], now: Date = Date()) -> [ReviewInbox.Entry] {
        grades.compactMap { grade in
            guard let raw = grade["id"] as? String, let id = UUID(uuidString: raw) else { return nil }
            let remembered = grade["remembered"] as? Bool ?? false
            let date = (grade["ts"] as? Double).map(Date.init(timeIntervalSince1970:)) ?? now
            return ReviewInbox.Entry(id: id, remembered: remembered, date: date)
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let grades = userInfo[Self.gradesKey] as? [[String: Any]] else { return }
        for entry in Self.entries(fromGrades: grades) {
            ReviewInbox.append(id: entry.id, remembered: entry.remembered, date: entry.date)
        }
        Task { @MainActor in
            self.lastSignature = ""
            NotificationCenter.default.post(name: .reviewInboxChanged, object: nil)
        }
    }
}
