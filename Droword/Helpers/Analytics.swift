import Foundation
import UIKit

enum Analytics {
    struct Event: Codable {
        let name: String
        let props: [String: String]
        let ts: Double
    }

    private static let queueKey = "analytics.queue"
    private static let lastActiveDayKey = "analytics.lastActiveDay"
    private static let maxQueue = 200
    private static let batchSize = 25
    private static var flushTask: Task<Void, Never>?
    private static var sending = false

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: AppStorageKeys.analyticsEnabled) as? Bool ?? true
    }

    static var installID: String {
        let defaults = UserDefaults.standard
        if let existing = defaults.string(forKey: AppStorageKeys.analyticsInstallID) {
            return existing
        }
        let fresh = UUID().uuidString
        defaults.set(fresh, forKey: AppStorageKeys.analyticsInstallID)
        return fresh
    }

    static func track(_ name: String, _ props: [String: String] = [:]) {
        guard isEnabled else { return }
        var queue = load()
        queue.append(Event(name: name, props: props, ts: Date().timeIntervalSince1970))
        save(Array(queue.suffix(maxQueue)))
        scheduleFlush(after: queue.count >= batchSize ? 0 : 20)
    }

    static func trackDailyActive(words: Int, isPremium: Bool) {
        let today = DateFormatting.dayFormatter.string(from: Date())
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: lastActiveDayKey) != today else { return }
        defaults.set(today, forKey: lastActiveDayKey)
        track("app_active", ["words": bucket(words), "pro": isPremium ? "1" : "0"])
    }

    static func bucket(_ count: Int) -> String {
        switch count {
        case 0: return "0"
        case 1...4: return "1-4"
        case 5...19: return "5-19"
        case 20...49: return "20-49"
        case 50...199: return "50-199"
        default: return "200+"
        }
    }

    static func resetForOptOut() {
        save([])
        UserDefaults.standard.removeObject(forKey: AppStorageKeys.analyticsInstallID)
    }

    static func flushNow() {
        scheduleFlush(after: 0)
    }

    private static func scheduleFlush(after seconds: Double) {
        flushTask?.cancel()
        flushTask = Task { @MainActor in
            if seconds > 0 {
                try? await Task.sleep(for: .seconds(seconds))
            }
            guard !Task.isCancelled else { return }
            await send()
        }
    }

    @MainActor
    private static func send() async {
        guard isEnabled, !sending, NetworkMonitor.shared.isConnected else { return }
        let queue = load()
        guard !queue.isEmpty else { return }
        sending = true
        defer { sending = false }

        let batch = Array(queue.prefix(50))
        let info = Bundle.main.infoDictionary
        #if DEBUG
        let build = "debug"
        #else
        let build = "release"
        #endif
        let body: [String: Any] = [
            "installID": installID,
            "appVersion": "\(info?["CFBundleShortVersionString"] as? String ?? "?")(\(info?["CFBundleVersion"] as? String ?? "?"))",
            "locale": Locale.preferredLanguages.first ?? "",
            "build": build,
            "os": UIDevice.current.systemVersion,
            "events": batch.map { ["name": $0.name, "props": $0.props, "ts": $0.ts] }
        ]
        do {
            let request = try APIClient.makeRequest(endpoint: "events", body: body)
            let (data, response) = try await APIClient.perform(request)
            _ = try APIClient.validateResponse(data, response)
            let remaining = load().dropFirst(batch.count)
            save(Array(remaining))
            if !remaining.isEmpty {
                scheduleFlush(after: 2)
            }
        } catch {
            return
        }
    }

    private static func load() -> [Event] {
        guard let data = UserDefaults.standard.data(forKey: queueKey),
              let events = try? JSONDecoder().decode([Event].self, from: data) else { return [] }
        return events
    }

    private static func save(_ events: [Event]) {
        if events.isEmpty {
            UserDefaults.standard.removeObject(forKey: queueKey)
            return
        }
        guard let data = try? JSONEncoder().encode(events) else { return }
        UserDefaults.standard.set(data, forKey: queueKey)
    }
}
