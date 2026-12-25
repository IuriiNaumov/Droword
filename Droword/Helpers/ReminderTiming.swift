import Foundation

enum ReminderTiming {
    static let minDays = 5
    static let windowDays = 14
    static let minShiftMinutes = 90
    static let offerCooldownDays = 21

    static func record(now: Date = Date(), defaults: UserDefaults = .standard) {
        var log = load(defaults)
        let day = DateFormatting.dayFormatter.string(from: now)
        guard log[day] == nil else { return }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        log[day] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let keep = log.keys.sorted().suffix(windowDays * 2)
        log = log.filter { keep.contains($0.key) }
        defaults.set(log, forKey: AppStorageKeys.studyTimeLog)
    }

    static func usualMinute(now: Date = Date(), defaults: UserDefaults = .standard) -> Int? {
        guard let start = Calendar.current.date(byAdding: .day, value: -windowDays, to: now) else { return nil }
        let startKey = DateFormatting.dayFormatter.string(from: start)
        let minutes = load(defaults)
            .filter { $0.key >= startKey }
            .map(\.value)
            .sorted()
        guard minutes.count >= minDays else { return nil }
        return minutes[minutes.count / 2]
    }

    static func suggestion(
        prefs: NotificationPreferences,
        notificationsOn: Bool,
        now: Date = Date(),
        defaults: UserDefaults = .standard
    ) -> (hour: Int, minute: Int)? {
        guard notificationsOn, prefs.dailyReminderEnabled else { return nil }
        if let offered = defaults.string(forKey: AppStorageKeys.reminderTimeOfferedDay),
           let offeredDate = DateFormatting.dayFormatter.date(from: offered),
           let days = Calendar.current.dateComponents([.day], from: offeredDate, to: now).day,
           days < offerCooldownDays {
            return nil
        }
        guard let usual = usualMinute(now: now, defaults: defaults) else { return nil }
        let rounded = (usual / 15) * 15
        let current = prefs.dailyReminderHour * 60 + prefs.dailyReminderMinute
        let distance = abs(rounded - current)
        guard min(distance, 24 * 60 - distance) >= minShiftMinutes else { return nil }
        return (rounded / 60, rounded % 60)
    }

    static func markOffered(now: Date = Date(), defaults: UserDefaults = .standard) {
        defaults.set(DateFormatting.dayFormatter.string(from: now), forKey: AppStorageKeys.reminderTimeOfferedDay)
    }

    private static func load(_ defaults: UserDefaults) -> [String: Int] {
        defaults.dictionary(forKey: AppStorageKeys.studyTimeLog) as? [String: Int] ?? [:]
    }
}
