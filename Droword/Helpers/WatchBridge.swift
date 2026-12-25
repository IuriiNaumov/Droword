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

        let due = words
            .filter {
                $0.fromLanguage == language
                    && !($0.translation ?? "").isEmpty
                    && WordDue.isDue(introduced: $0.introduced, dueDate: $0.dueDate, now: now)
            }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
        let cards: [[String: String]] = due.prefix(Self.maxCards).map { word in
            var card = ["id": word.id.uuidString, "w": word.word, "t": word.translation ?? ""]
            if let transcription = word.transcription, !transcription.isEmpty {
                card["p"] = transcription
            }
            return card
        }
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

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let grades = userInfo[Self.gradesKey] as? [[String: Any]] else { return }
        for grade in grades {
            guard let raw = grade["id"] as? String, let id = UUID(uuidString: raw) else { continue }
            let remembered = grade["remembered"] as? Bool ?? false
            let date = (grade["ts"] as? Double).map(Date.init(timeIntervalSince1970:)) ?? Date()
            ReviewInbox.append(id: id, remembered: remembered, date: date)
        }
        Task { @MainActor in
            self.lastSignature = ""
            NotificationCenter.default.post(name: .reviewInboxChanged, object: nil)
        }
    }
}
