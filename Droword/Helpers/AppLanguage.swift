import Foundation
import ObjectiveC
import SwiftUI

extension Notification.Name {
    nonisolated static let appLanguageChanged = Notification.Name("appLanguageChanged")
}

nonisolated enum AppLanguage {
    static let supported = ["en", "ru", "de", "es", "fr", "it", "pt-PT", "ja", "ko", "ar", "zh-Hans", "zh-Hant"]

    private static let byNative: [String: String] = [
        "English": "en",
        "Русский": "ru",
        "Deutsch": "de",
        "Español": "es",
        "Français": "fr",
        "Italiano": "it",
        "Português": "pt-PT",
        "日本語": "ja",
        "한국어": "ko",
        "العربية": "ar",
        "中文": "zh-Hans"
    ]

    nonisolated(unsafe) static var activeBundle: Bundle?
    nonisolated(unsafe) private static var installed = false
    nonisolated(unsafe) static var settingsOpen = false
    nonisolated(unsafe) static var reopenSettings = false
    nonisolated(unsafe) static var openLanguagePair = false

    static func code(forNative name: String) -> String? {
        byNative[name]
    }

    static var override: String? {
        guard let stored = UserDefaults.standard.string(forKey: AppStorageKeys.appLanguage),
              supported.contains(stored) else { return nil }
        return stored
    }

    static var code: String {
        override ?? systemCode
    }

    static var locale: Locale {
        guard let override else { return .current }
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: override)
        components.region = Locale.current.region
        return Locale(components: components)
    }

    static var layoutDirection: LayoutDirection {
        code == "ar" ? .rightToLeft : .leftToRight
    }

    static var systemCode: String {
        let preferred = Locale.preferredLanguages.first ?? Locale.current.identifier
        let id = preferred.replacingOccurrences(of: "_", with: "-")
        let lower = id.lowercased()
        if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
            return "zh-Hant"
        }
        if lower.hasPrefix("zh") { return "zh-Hans" }
        if lower.hasPrefix("pt") { return "pt-PT" }
        return String(id.prefix(2))
    }

    static func bootstrap() {
        if !installed {
            object_setClass(Bundle.main, OverridingBundle.self)
            for name in [
                "localizedStringForKey:value:table:localization:",
                "localizedStringForKey:value:table:localizations:",
                "_localizedStringForKey:value:table:localizations:"
            ] {
                redirect(NSSelectorFromString(name))
            }
            installed = true
        }
        if let stored = override, stored != systemCode {
            UserDefaults.standard.removeObject(forKey: AppStorageKeys.appLanguage)
        }
        load(override)
    }

    private static func redirect(_ selector: Selector) {
        guard let method = class_getInstanceMethod(Bundle.self, selector),
              let types = method_getTypeEncoding(method) else { return }
        typealias Original = @convention(c) (AnyObject, Selector, NSString?, NSString?, NSString?, AnyObject?) -> NSString
        let original = unsafeBitCast(method_getImplementation(method), to: Original.self)
        let block: @convention(block) (AnyObject, NSString?, NSString?, NSString?, AnyObject?) -> NSString = { object, key, value, table, extra in
            if let bundle = activeBundle, let key {
                return bundle.localizedString(forKey: key as String, value: value as String?, table: table as String?) as NSString
            }
            return original(object, selector, key, value, table, extra)
        }
        class_addMethod(OverridingBundle.self, selector, imp_implementationWithBlock(block), types)
    }

    static func offersSwitch(toNative name: String) -> Bool {
        guard let next = code(forNative: name) else { return false }
        return next != code
    }

    static func follow(native name: String) {
        let next = code(forNative: name)
        guard next != override else { return }
        let defaults = UserDefaults.standard
        if let next {
            defaults.set(next, forKey: AppStorageKeys.appLanguage)
            defaults.set([next], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: AppStorageKeys.appLanguage)
            defaults.removeObject(forKey: "AppleLanguages")
        }
        load(next)
        reopenSettings = settingsOpen
        NotificationCenter.default.post(name: .appLanguageChanged, object: nil)
    }

    private static func load(_ code: String?) {
        guard let code, let path = Bundle.main.path(forResource: code, ofType: "lproj") else {
            activeBundle = nil
            return
        }
        activeBundle = Bundle(path: path)
    }
}

private final class OverridingBundle: Bundle, @unchecked Sendable {
    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        if let bundle = AppLanguage.activeBundle {
            return bundle.localizedString(forKey: key, value: value, table: tableName)
        }
        return super.localizedString(forKey: key, value: value, table: tableName)
    }
}
