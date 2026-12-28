import Foundation

enum SpeechLocale {
    static func localeIdentifier(for language: String) -> String {
        let map: [String: String] = [
            "English": "en-US", "Español": "es-ES", "Русский": "ru-RU", "Français": "fr-FR",
            "Deutsch": "de-DE", "Italiano": "it-IT", "Português": "pt-PT", "한국어": "ko-KR",
            "中文": "zh-CN", "日本語": "ja-JP", "العربية": "ar-SA", "हिन्दी": "hi-IN",
            "Українська": "uk-UA", "Türkçe": "tr-TR", "Ελληνικά": "el-GR", "Nederlands": "nl-NL",
            "Polski": "pl-PL", "Svenska": "sv-SE", "Norsk": "nb-NO", "Dansk": "da-DK",
            "Suomi": "fi-FI", "Tiếng Việt": "vi-VN", "Bahasa Indonesia": "id-ID", "ไทย": "th-TH",
            "עברית": "he-IL", "Čeština": "cs-CZ", "Română": "ro-RO", "Magyar": "hu-HU"
        ]
        return map[language] ?? "en-US"
    }
}
