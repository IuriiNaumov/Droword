import SwiftUI
import UserNotifications
import UIKit
import CoreText
import CoreSpotlight

class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        if response.actionIdentifier != UNNotificationDefaultActionIdentifier,
           await NotificationManager.shared.handleQuizAction(response) {
            return
        }
        if response.notification.request.content.userInfo[NotificationManager.pathInfoKey] as? Bool == true {
            Analytics.track("path_notification_open")
            await MainActor.run {
                SplashGate.skip = true
                SplashGate.pendingLearningPath = true
                NotificationCenter.default.post(name: .skipSplash, object: nil)
                NotificationCenter.default.post(name: .openLearningPath, object: nil)
            }
            return
        }
        guard let word = response.notification.request.content.userInfo[NotificationManager.wordInfoKey] as? String,
              !word.isEmpty else { return }
        await MainActor.run {
            SplashGate.skip = true
            SplashGate.pendingDictionarySearch = word
            NotificationCenter.default.post(name: .skipSplash, object: nil)
            NotificationCenter.default.post(name: .openDictionarySearch, object: nil)
        }
    }
}

@main
struct DrowordApp: App {
    @StateObject private var store = WordsStore()
    @StateObject private var suggested = SuggestedWordsStore()
    @StateObject private var languageStore = LanguageStore()
    @StateObject private var themeStore = ThemeStore()
    @StateObject private var badgeStore = BadgeStore()

    @AppStorage(AppStorageKeys.appAppearance) private var storedAppearance: String = AppAppearance.system.rawValue
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.hasUsedTrial) private var hasUsedTrial: Bool = false
    @AppStorage(AppStorageKeys.trialStartDate) private var trialStartDate: String = ""
    @Environment(\.scenePhase) private var scenePhase
    @State private var languageCode = AppLanguage.code

    private let notificationDelegate = NotificationDelegate()
    @State private var enrichmentService: WordEnrichmentService?
    @StateObject private var studyTimeTracker = StudyTimeTracker.shared

    private var appearance: AppAppearance {
        AppAppearance(rawValue: storedAppearance) ?? .system
    }

    init() {
        UITestSeed.applyIfNeeded()
        AppLanguage.bootstrap()
        migrateNotificationSettings()
        configureNavigationBarTint()
        setupNotifications()
        checkTrialPeriod()
        SharedScanInbox.startListening()
        Self.registerBundledFonts()
        Task.detached(priority: .background) {
            _ = UIFont(name: "Onest-Regular", size: 14)
            _ = UIFont(name: "Onest-Medium", size: 14)
            _ = UIFont(name: "Onest-SemiBold", size: 14)
            _ = UIFont(name: "Onest-Bold", size: 14)
            _ = UIFont(name: "Onest-ExtraBold", size: 14)
            _ = UIFont(name: "Onest-Black", size: 14)
            _ = UIFont(name: "PixelifySans-Regular", size: 14)
            _ = UIFont(name: "PixelifySans-Medium", size: 14)
            _ = UIFont(name: "PixelifySans-SemiBold", size: 14)
            _ = UIFont(name: "PixelifySans-Bold", size: 14)
        }
    }

    private static func registerBundledFonts() {
        let files = [
            "Onest-Regular",
            "Onest-Medium",
            "Onest-SemiBold",
            "Onest-Bold",
            "Onest-ExtraBold",
            "Onest-Black",
            "PixelifySans-Regular",
            "PixelifySans-Medium",
            "PixelifySans-SemiBold",
            "PixelifySans-Bold"
        ]
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else {
                #if DEBUG
                print("⚠️ Missing font file in bundle: \(name).ttf")
                #endif
                continue
            }
            var error: Unmanaged<CFError>?
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
            #if DEBUG
            if let error {
                print("⚠️ Font register failed \(name): \(error.takeUnretainedValue())")
            }
            #endif
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .id(languageCode)
                .environment(\.locale, AppLanguage.locale)
                .environment(\.layoutDirection, AppLanguage.layoutDirection)
                .onReceive(NotificationCenter.default.publisher(for: .appLanguageChanged)) { _ in
                    SplashGate.skip = true
                    languageCode = AppLanguage.code
                    scheduleSmartNotifications()
                }
                .preferredColorScheme(appearance.colorScheme)
                .tint(themeStore.mainAccentColor)
                .animation(.easeInOut(duration: 0.4), value: themeStore.palette)
                .environment(\.stickerStyle, themeStore.stickerStyle)
                .environmentObject(store)
                .environmentObject(suggested)
                .environmentObject(languageStore)
                .environmentObject(themeStore)
                .environmentObject(badgeStore)
                .environmentObject(studyTimeTracker)
                .task {
                    if enrichmentService == nil {
                        enrichmentService = WordEnrichmentService(store: store, languageStore: languageStore)
                    }
                    WatchBridge.shared.activate()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        NotificationManager.shared.clearBadge()
                        store.reloadFromDisk()
                        let reviewed = store.applyReviewInbox()
                        if reviewed > 0 {
                            Analytics.track("quick_review", ["count": "\(reviewed)"])
                        }
                        Analytics.trackDailyActive(words: store.words.count, isPremium: isPremium)
                        if SharedScanInbox.hasPending {
                            SplashGate.skip = true
                            SplashGate.pendingScan = true
                            NotificationCenter.default.post(name: .skipSplash, object: nil)
                            NotificationCenter.default.post(name: .openScan, object: nil)
                        }
                        enrichmentService?.retryEnrichment()
                        scheduleSmartNotifications()
                        checkTrialPeriod()
                        let storedIcon = UserDefaults.standard.string(forKey: AppIconStyle.storageKey) ?? AppIconStyle.defaultStyle.rawValue
                        let resolvedIcon = AppIconStyle.resolved(storedIcon)
                        if resolvedIcon.rawValue != storedIcon {
                            AppIconChanger.apply(resolvedIcon) { _ in }
                        } else {
                            AppIconChanger.syncStoredStyleWithSystem()
                        }
                        if !isPremium && themeStore.palette != .colorful {
                            themeStore.set(.colorful)
                        }
                        studyTimeTracker.resumeSession()
                        WatchBridge.shared.push(words: store.words, language: languageStore.learningLanguage)
                    case .inactive, .background:
                        let todayMins = studyTimeTracker.todaySeconds / 60
                        DailyChallengeManager.shared.updateStudyMinutes(todayMins)
                        studyTimeTracker.pauseSession()
                        store.flushPendingSave()
                        if newPhase == .background {
                            scheduleSmartNotifications()
                        }
                        SpotlightIndexer.update(words: store.words)
                        WatchBridge.shared.push(words: store.words, language: languageStore.learningLanguage)
                        Analytics.flushNow()
                    @unknown default:
                        break
                    }
                }
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    guard let word = SpotlightIndexer.headword(for: activity, in: store.words) else { return }
                    SplashGate.skip = true
                    SplashGate.pendingDictionarySearch = word
                    NotificationCenter.default.post(name: .skipSplash, object: nil)
                    NotificationCenter.default.post(name: .openDictionarySearch, object: nil)
                }
                .onReceive(NotificationCenter.default.publisher(for: .reviewInboxChanged)) { _ in
                    store.applyReviewInbox()
                    WatchBridge.shared.push(words: store.words, language: languageStore.learningLanguage)
                }
                .onOpenURL { url in
                    handleIncomingURL(url)
                }
                .onChange(of: themeStore.palette) { _, newPalette in
                    Self.applyNavigationTint(for: newPalette.rawValue)
                }
                .onChange(of: themeStore.customAccentHex) { _, _ in
                    if themeStore.palette == .custom {
                        Self.applyNavigationTint(for: "custom")
                    }
                }
        }
    }

    private func setupNotifications() {
        UNUserNotificationCenter.current().delegate = notificationDelegate
        NotificationManager.shared.registerCategories()
    }

    private static func applyNavigationTint(for paletteRaw: String) {
        let tintColor: UIColor
        switch paletteRaw {
        case "duolingo":
            tintColor = UIColor(red: 0.345, green: 0.8, blue: 0.008, alpha: 1)
        case "pixel":
            tintColor = UIColor(red: 0.839, green: 0.157, blue: 0.157, alpha: 1)
        case "glass":
            tintColor = UIColor.systemBlue
        case "custom":
            let hex = UserDefaults.standard.string(forKey: AppStorageKeys.customThemeAccentHex)
                ?? ThemeStore.defaultCustomAccentHex
            tintColor = UIColor(Color(hex: hex))
        default:
            tintColor = UIColor(named: "AccentBlue") ?? .systemBlue
        }
        UINavigationBar.appearance().tintColor = tintColor
        for scene in UIApplication.shared.connectedScenes {
            if let windowScene = scene as? UIWindowScene {
                for window in windowScene.windows {
                    window.tintColor = tintColor
                }
            }
        }
    }

    private func configureNavigationBarTint() {
        let raw = UserDefaults.standard.string(forKey: "appThemePalette") ?? "colorful"
        Self.applyNavigationTint(for: raw)
    }

    private func scheduleSmartNotifications() {
        let prefs = NotificationPreferences.fromDefaults()
        let lastActiveDay = UserDefaults.standard.string(forKey: AppStorageKeys.lastActiveDay) ?? ""
        let lastActive = DateFormatting.dayFormatter.date(from: lastActiveDay)

        NotificationManager.shared.rescheduleAll(
            prefs: prefs,
            allWords: store.words,
            lastActiveDate: lastActive
        )
    }

    private func migrateNotificationSettings() {
        let d = UserDefaults.standard
        let migrated = d.bool(forKey: "notifSettingsMigratedV2")
        guard !migrated else { return }

        if d.object(forKey: AppStorageKeys.notifDailyReminders) != nil {
            let oldDailyReminders = d.bool(forKey: AppStorageKeys.notifDailyReminders)
            d.set(oldDailyReminders, forKey: AppStorageKeys.notifGlobalEnabled)
            d.set(oldDailyReminders, forKey: AppStorageKeys.notifDailyReminderEnabled)
        } else {
            d.set(false, forKey: AppStorageKeys.notifGlobalEnabled)
            d.set(true, forKey: AppStorageKeys.notifDailyReminderEnabled)
        }

        d.set(12, forKey: AppStorageKeys.notifDailyReminderHour)
        d.set(0, forKey: AppStorageKeys.notifDailyReminderMinute)
        d.set(false, forKey: AppStorageKeys.notifVocabEnabled)
        d.set(true, forKey: AppStorageKeys.notifVocabShowTranscription)
        d.set(true, forKey: AppStorageKeys.notifVocabShowTranslation)
        d.set(false, forKey: AppStorageKeys.notifVocabIncludeMastered)
        d.set(3, forKey: AppStorageKeys.notifVocabFrequency)
        d.set(9, forKey: AppStorageKeys.notifVocabStartHour)
        d.set(0, forKey: AppStorageKeys.notifVocabStartMinute)
        d.set(18, forKey: AppStorageKeys.notifVocabEndHour)
        d.set(0, forKey: AppStorageKeys.notifVocabEndMinute)

        d.set(true, forKey: "notifSettingsMigratedV2")
    }

    private func checkTrialPeriod() {
        let df = DateFormatting.dayFormatter

        if !hasUsedTrial, let keychainDate = TrialKeychain.loadStartDate() {
            hasUsedTrial = true
            trialStartDate = keychainDate
        }

        guard hasUsedTrial, !trialStartDate.isEmpty,
              let start = df.date(from: trialStartDate) else { return }

        let daysSinceStart = Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 0
        if daysSinceStart > 7 && isPremium {
            let hasPurchased = UserDefaults.standard.bool(forKey: "hasRealPurchase")
            if !hasPurchased {
                isPremium = false
                UserDefaults.standard.set(false, forKey: AppStorageKeys.seasonalEffectsEnabled)
                if let savedPalette = UserDefaults.standard.string(forKey: "appThemePalette"),
                   savedPalette != ThemeStore.Palette.colorful.rawValue {
                    UserDefaults.standard.set(ThemeStore.Palette.colorful.rawValue, forKey: "appThemePalette")
                }
            }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        if let payload = SharedWordLink.payload(from: url) {
            SplashGate.skip = true
            SplashGate.pendingSharedCard = payload
            NotificationCenter.default.post(name: .skipSplash, object: nil)
            NotificationCenter.default.post(name: .sharedCardReceived, object: nil)
            return
        }
        if let list = SharedWordLink.listPayload(from: url) {
            SplashGate.skip = true
            SplashGate.pendingSharedList = list
            NotificationCenter.default.post(name: .skipSplash, object: nil)
            NotificationCenter.default.post(name: .sharedCardReceived, object: nil)
            return
        }
        guard url.scheme == "droword" else { return }
        let host = url.host ?? ""
        if host == "extract" {
            SharedScanInbox.clear()
            let defaults = UserDefaults(suiteName: "group.com.droword.shared")
            let text = defaults?.string(forKey: "pendingSharedText") ?? ""
            defaults?.removeObject(forKey: "pendingSharedText")
            NotificationCenter.default.post(
                name: .sharedTextReceived,
                object: nil,
                userInfo: ["text": text]
            )
            return
        }
        if host == "scan" {
            SplashGate.skip = true
            SplashGate.pendingScan = true
            NotificationCenter.default.post(name: .skipSplash, object: nil)
            NotificationCenter.default.post(name: .openScan, object: nil)
            return
        }
        if host == "add" {
            SharedScanInbox.clear()
            let word = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "word" })?.value ?? ""
            let defaults = UserDefaults(suiteName: "group.com.droword.shared")
            SplashGate.skip = true
            SplashGate.pendingAddWord = word
            NotificationCenter.default.post(name: .skipSplash, object: nil)
            if word.isEmpty, let pending = defaults?.string(forKey: "pendingSharedWord"), !pending.isEmpty {
                defaults?.removeObject(forKey: "pendingSharedWord")
                NotificationCenter.default.post(
                    name: .sharedWordReceived,
                    object: nil,
                    userInfo: ["word": pending]
                )
            } else {
                NotificationCenter.default.post(
                    name: .sharedWordReceived,
                    object: nil,
                    userInfo: ["word": word]
                )
            }
            return
        }
        NotificationCenter.default.post(
            name: .openFromWidget,
            object: nil,
            userInfo: ["host": host]
        )
    }
}

extension Notification.Name {
    static let sharedWordReceived = Notification.Name("sharedWordReceived")
    static let sharedTextReceived = Notification.Name("sharedTextReceived")
    static let sharedCardReceived = Notification.Name("sharedCardReceived")
    static let sharedImageReceived = Notification.Name("sharedImageReceived")
    static let copiedToClipboard = Notification.Name("copiedToClipboard")
    static let perfectQuizCompleted = Notification.Name("perfectQuizCompleted")
    static let openFromWidget = Notification.Name("openFromWidget")
    static let openAddWord = Notification.Name("openAddWord")
    static let openScan = Notification.Name("openScan")
    static let skipSplash = Notification.Name("skipSplash")
    static let openDictionarySearch = Notification.Name("openDictionarySearch")
    static let openLearningPath = Notification.Name("openLearningPath")
}

enum SplashGate {
    static var skip = false
    static var pendingAddWord: String?
    static var pendingScan = false
    static var pendingDictionarySearch: String?
    static var pendingLearningPath = false
    static var pendingSharedCard: SharedWordPayload?
    static var pendingSharedList: SharedWordListPayload?
}
