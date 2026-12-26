import Foundation

enum TrialPeriod {
    static let length = 7
    static let paletteKey = "appThemePalette"

    static func daysPassed(since startDay: String, now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard !startDay.isEmpty, let start = DateFormatting.dayFormatter.date(from: startDay) else { return nil }
        let today = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: today).day
    }

    static func isActive(startDay: String, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let passed = daysPassed(since: startDay, now: now, calendar: calendar) else { return false }
        return passed >= 0 && passed < length
    }

    static func daysRemaining(startDay: String, now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard isActive(startDay: startDay, now: now, calendar: calendar),
              let passed = daysPassed(since: startDay, now: now, calendar: calendar) else { return nil }
        return length - passed
    }

    static func premiumAfterRefresh(hasPurchase: Bool, defaults: UserDefaults = .standard, now: Date = Date()) -> Bool {
        if hasPurchase { return true }
        guard defaults.bool(forKey: AppStorageKeys.hasUsedTrial) else { return false }
        return isActive(startDay: defaults.string(forKey: AppStorageKeys.trialStartDate) ?? "", now: now)
    }

    static func reconcile(keychainStart: String?, defaults: UserDefaults = .standard, now: Date = Date()) {
        if !defaults.bool(forKey: AppStorageKeys.hasUsedTrial), let keychainStart {
            defaults.set(true, forKey: AppStorageKeys.hasUsedTrial)
            defaults.set(keychainStart, forKey: AppStorageKeys.trialStartDate)
        }
        guard defaults.bool(forKey: AppStorageKeys.hasUsedTrial),
              !defaults.bool(forKey: AppStorageKeys.hasRealPurchase) else { return }
        let start = defaults.string(forKey: AppStorageKeys.trialStartDate) ?? ""
        guard daysPassed(since: start, now: now) != nil else { return }
        if isActive(startDay: start, now: now) {
            defaults.set(true, forKey: AppStorageKeys.isPremium)
        } else if defaults.bool(forKey: AppStorageKeys.isPremium) {
            defaults.set(false, forKey: AppStorageKeys.isPremium)
            lockProExtras(defaults: defaults)
        }
    }

    static func lockProExtras(defaults: UserDefaults = .standard) {
        defaults.set(false, forKey: AppStorageKeys.seasonalEffectsEnabled)
        if let saved = defaults.string(forKey: paletteKey), saved != ThemeStore.Palette.colorful.rawValue {
            defaults.set(ThemeStore.Palette.colorful.rawValue, forKey: paletteKey)
        }
    }
}
