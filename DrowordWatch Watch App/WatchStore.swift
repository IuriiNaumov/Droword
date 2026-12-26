import Combine
import Foundation
import WatchConnectivity
import WidgetKit

struct WatchCard: Codable, Identifiable, Equatable {
    let id: String
    let word: String
    let translation: String
    let transcription: String?
}

enum WatchShared {
    static let appGroup = "group.com.droword.shared"
    static let cardsKey = "watch.cards"
    static let dueCountKey = "watch.dueCount"
    static let doneKey = "watch.doneToday"
    static let doneDayKey = "watch.doneDay"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func todayKey(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func loadCards() -> [WatchCard] {
        guard let data = defaults.data(forKey: cardsKey),
              let cards = try? JSONDecoder().decode([WatchCard].self, from: data) else { return [] }
        return cards
    }

    static var doneToday: Int {
        defaults.string(forKey: doneDayKey) == todayKey() ? defaults.integer(forKey: doneKey) : 0
    }
}

@MainActor
final class WatchStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var cards: [WatchCard] = []
    @Published private(set) var doneToday = 0
    @Published private(set) var hasSynced = false

    override init() {
        super.init()
        cards = WatchShared.loadCards()
        doneToday = WatchShared.doneToday
        hasSynced = WatchShared.defaults.object(forKey: WatchShared.dueCountKey) != nil
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    var current: WatchCard? { cards.first }

    func grade(_ card: WatchCard, remembered: Bool) {
        cards.removeAll { $0.id == card.id }
        doneToday = WatchShared.doneToday + 1
        let defaults = WatchShared.defaults
        defaults.set(WatchShared.todayKey(), forKey: WatchShared.doneDayKey)
        defaults.set(doneToday, forKey: WatchShared.doneKey)
        save(cards, dueCount: cards.count)
        if WCSession.isSupported(), WCSession.default.activationState == .activated {
            WCSession.default.transferUserInfo([
                "grades": [["id": card.id, "remembered": remembered, "ts": Date().timeIntervalSince1970]]
            ])
        }
    }

    private func apply(context: [String: Any]) {
        guard let raw = context["cards"] as? [[String: String]] else { return }
        let incoming = raw.compactMap { item -> WatchCard? in
            guard let id = item["id"], let word = item["w"], let translation = item["t"] else { return nil }
            return WatchCard(id: id, word: word, translation: translation, transcription: item["p"])
        }
        cards = incoming
        hasSynced = true
        save(incoming, dueCount: context["dueCount"] as? Int ?? incoming.count)
    }

    private func save(_ cards: [WatchCard], dueCount: Int) {
        let defaults = WatchShared.defaults
        if let data = try? JSONEncoder().encode(cards) {
            defaults.set(data, forKey: WatchShared.cardsKey)
        }
        defaults.set(dueCount, forKey: WatchShared.dueCountKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        guard !context.isEmpty else { return }
        Task { @MainActor in self.apply(context: context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.apply(context: applicationContext) }
    }
}
