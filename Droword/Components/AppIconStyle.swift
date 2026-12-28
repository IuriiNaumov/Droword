import SwiftUI
import UIKit

enum AppIconStyle: String, CaseIterable, Identifiable {
    case classic
    case christmas
    case sticker
    case bauhaus
    case riso
    case comic
    case closeup
    case denim
    case checker
    case paper
    case aura
    case led
    case glass
    case owl
    case pixel
    case pride

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return String(localized: "Main")
        case .christmas: return String(localized: "Christmas")
        case .sticker: return String(localized: "Sticker")
        case .bauhaus: return String(localized: "Bauhaus")
        case .riso: return String(localized: "Riso")
        case .comic: return String(localized: "Comic")
        case .closeup: return String(localized: "Close-up")
        case .denim: return String(localized: "Denim")
        case .checker: return String(localized: "Checkerboard")
        case .paper: return String(localized: "Paper")
        case .aura: return String(localized: "Aura")
        case .led: return String(localized: "LED")
        case .glass: return String(localized: "Liquid Glass")
        case .owl: return String(localized: "Green Owl")
        case .pixel: return String(localized: "8-bit")
        case .pride: return "Pride"
        }
    }

    var alternateIconName: String? {
        switch self {
        case .classic: return "AppIconClassic"
        case .christmas: return nil
        case .sticker: return "AppIconSticker"
        case .bauhaus: return "AppIconBauhaus"
        case .riso: return "AppIconRiso"
        case .comic: return "AppIconComic"
        case .closeup: return "AppIconCloseup"
        case .denim: return "AppIconDenim"
        case .checker: return "AppIconChecker"
        case .paper: return "AppIconPaper"
        case .aura: return "AppIconAura"
        case .led: return "AppIconLED"
        case .glass: return "AppIconGlass"
        case .owl: return "AppIconOwl"
        case .pixel: return "AppIconPixel"
        case .pride: return "AppIconPride"
        }
    }

    var requiresPremium: Bool {
        switch self {
        case .classic, .christmas: return false
        default: return true
        }
    }

    var accentColor: Color {
        switch self {
        case .classic: return Color(hex: "#1C1C1E")
        case .christmas: return Color(hex: "#3BB54A")
        case .sticker: return Color(hex: "#7A5AF8")
        case .bauhaus: return Color(hex: "#E8412C")
        case .riso: return Color(hex: "#FF4F9A")
        case .comic: return Color(hex: "#FFB000")
        case .closeup: return Color(hex: "#7A5AF8")
        case .denim: return Color(hex: "#2E4E86")
        case .checker: return Color(hex: "#B9A6FF")
        case .paper: return Color(hex: "#F2483D")
        case .aura: return Color(hex: "#FF5FA2")
        case .led: return Color(hex: "#7CFF6B")
        case .glass: return Color(hex: "#007AFF")
        case .owl: return Color(hex: "#58CC02")
        case .pixel: return Color(hex: "#E03131")
        case .pride: return Color(hex: "#E40303")
        }
    }

    static let storageKey = "preferredAppIconStyle"
    static let defaultStyle: AppIconStyle = .christmas

    static var customizationCases: [AppIconStyle] { allCases }

    static func resolved(_ raw: String) -> AppIconStyle {
        if ["ember", "sun", "wordCoral", "jelly"].contains(raw) { return .comic }
        if ["night", "ocean", "wordSky", "chrome"].contains(raw) { return .aura }
        if ["grain", "wordInk", "neon"].contains(raw) { return .led }
        if ["forest", "wordLime", "clay"].contains(raw) { return .closeup }
        if ["wordPaper", "gold"].contains(raw) { return .paper }
        if raw == "crystal" { return .glass }
        if raw == "anime" { return .classic }
        if ["progress", "gay", "bi", "trans", "lesbian"].contains(raw) { return .pride }
        if ["hearts", "glasses", "dizzy", "sleepy"].contains(raw) { return .classic }
        if raw == "plain" { return .classic }
        return AppIconStyle(rawValue: raw) ?? .classic
    }
}

struct AppIconArtwork: View {
    let style: AppIconStyle
    var size: CGFloat = 64

    var body: some View {
        Group {
            if let image = previewImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
                        .fill(style == .classic ? Color.white : style.accentColor)
                    quotesMark
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
    }

    private var previewImage: UIImage? {
        UIImage(named: style.alternateIconName ?? "AppIconChristmas")
    }

    private var quotesMark: some View {
        quotes(color: style == .classic ? Color(hex: "#1C1C1E") : .white)
    }

    private func quotes(color: Color) -> some View {
        HStack(spacing: size * 0.08) {
            QuoteMarkShape()
                .fill(color)
                .frame(width: size * 0.22, height: size * 0.36)
            QuoteMarkShape()
                .fill(color)
                .frame(width: size * 0.22, height: size * 0.36)
        }
    }
}

private struct QuoteMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let r = min(w, h) * 0.42
        path.move(to: CGPoint(x: 0, y: r))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h * 0.38))
        path.addLine(to: CGPoint(x: w * 0.46, y: h * 0.38))
        path.addLine(to: CGPoint(x: w * 0.46, y: h))
        path.addLine(to: CGPoint(x: 0, y: h))
        path.closeSubpath()
        return path
    }
}

enum AppIconChanger {
    static var currentStyle: AppIconStyle {
        let raw = UserDefaults.standard.string(forKey: AppIconStyle.storageKey) ?? AppIconStyle.defaultStyle.rawValue
        return AppIconStyle.resolved(raw)
    }

    @MainActor
    static func syncStoredStyleWithSystem() {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let systemName = UIApplication.shared.alternateIconName
        guard let style = AppIconStyle.allCases.first(where: { $0.alternateIconName == systemName }) else { return }
        if UserDefaults.standard.string(forKey: AppIconStyle.storageKey) != style.rawValue {
            UserDefaults.standard.set(style.rawValue, forKey: AppIconStyle.storageKey)
        }
    }

    static func apply(_ style: AppIconStyle, completion: @escaping (Bool) -> Void) {
        UserDefaults.standard.set(style.rawValue, forKey: AppIconStyle.storageKey)

        guard UIApplication.shared.supportsAlternateIcons else {
            completion(style.alternateIconName == nil)
            return
        }

        let name = style.alternateIconName

        if name != nil, !hasAlternateIcon(named: name!) {
            UIApplication.shared.setAlternateIconName(nil) { _ in
                completion(style.alternateIconName == nil)
            }
            return
        }

        UIApplication.shared.setAlternateIconName(name) { error in
            completion(error == nil || style.alternateIconName == nil)
        }
    }

    private static func hasAlternateIcon(named name: String) -> Bool {
        guard
            let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
            let alternate = icons["CFBundleAlternateIcons"] as? [String: Any]
        else { return false }
        return alternate[name] != nil
    }
}

#Preview {
    HStack(spacing: 16) {
        AppIconArtwork(style: .classic, size: 72)
        AppIconArtwork(style: .owl, size: 72)
        AppIconArtwork(style: .pixel, size: 72)
        AppIconArtwork(style: .sticker, size: 72)
    }
    .padding()
}
