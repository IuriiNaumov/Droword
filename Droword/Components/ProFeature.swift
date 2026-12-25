import SwiftUI

enum ProFeature: String, CaseIterable, Identifiable {
    case pathSteps
    case mistakeDrills
    case levelCheck
    case translations
    case voice
    case suggestions
    case stories
    case scans
    case themes
    case seasonal
    case icons

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .pathSteps: "Your path"
        case .mistakeDrills: "Mistake drills"
        case .levelCheck: "Level check"
        case .translations: "AI translations"
        case .voice: "Voice pronunciation"
        case .suggestions: "Word suggestions"
        case .stories: "Stories"
        case .scans: "Photo scans"
        case .themes: "Themes"
        case .seasonal: "Seasonal effects"
        case .icons: "App icons"
        }
    }

    func titleText(accent: Color) -> Text {
        guard self == .pathSteps else { return Text(title) }
        let base = AttributedString(String(localized: "Your path") + " ")
        var tail = AttributedString(String(localized: "no limit"))
        tail.foregroundColor = accent
        return Text(base + tail)
    }

    var detail: LocalizedStringKey {
        switch self {
        case .pathSteps: "A new 2-minute step whenever you're in the mood, not just one a day."
        case .mistakeDrills: "Short drills built from your own mistakes, as many as you need."
        case .levelCheck: "Check your level any time and watch it climb."
        case .translations: "Every word gets a full card: translation, example, and how to use it."
        case .voice: "Hear a word or a sentence as many times as you want."
        case .suggestions: "New words for your level, ready to save."
        case .stories: "A short story from your words, then a few questions."
        case .scans: "Photograph a page and turn the words into cards."
        case .themes: "Green Owl, Liquid Glass, 8-bit, and your own accent."
        case .seasonal: "Snow, leaves, and light that follow the season."
        case .icons: "Pick an icon from the PRO shelf."
        }
    }

    var symbol: String {
        switch self {
        case .pathSteps: "map"
        case .mistakeDrills: "arrow.triangle.2.circlepath"
        case .levelCheck: "chart.line.uptrend.xyaxis"
        case .translations: "wand.and.stars"
        case .voice: "speaker.wave.2"
        case .suggestions: "lightbulb"
        case .stories: "book"
        case .scans: "camera"
        case .themes: "paintpalette"
        case .seasonal: "sparkles"
        case .icons: "app"
        }
    }
}
