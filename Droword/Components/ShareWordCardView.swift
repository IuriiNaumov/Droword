import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

struct ShareWordCardView: View {
    let word: StoredWord
    @ObservedObject var themeStore: ThemeStore
    var cardWidth: CGFloat = 320

    private var example: String? {
        guard let example = word.example, !example.isEmpty else { return nil }
        return example
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            leadingText(word.word, font: themeStore.semibold(34), color: themeStore.mainText)
                .tracking(themeStore.isPixel ? 0 : -0.4)

            if let transcription = word.transcription, !transcription.isEmpty {
                leadingText("[\(transcription)]", font: themeStore.regular(15), color: themeStore.secondaryText)
            }

            if !word.type.isEmpty {
                leadingText(WordTypeLabel.display(word.type).capitalized, font: themeStore.regular(14), color: themeStore.secondaryText)
            }

            if let translation = word.translation, !translation.isEmpty {
                leadingText(translation, font: themeStore.medium(22), color: themeStore.mainText)
                    .padding(.top, 2)
            }

            if let example {
                Text(highlightedSentence(example))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
        .padding(20)
        .frame(width: cardWidth, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .environmentObject(themeStore)
    }

    private func leadingText(_ text: String, font: Font, color: Color) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func highlightedSentence(_ sentence: String) -> AttributedString {
        HighlightedExample.make(
            example: sentence,
            word: word.word,
            forms: word.forms,
            baseColor: UIColor(themeStore.mainText),
            highlightColor: UIColor(themeStore.accentGold),
            baseFont: themeStore.uiFont(size: 17, weight: .regular),
            highlightFont: themeStore.uiFont(size: 17, weight: .bold)
        )
    }
}

struct ShareWordPosterView: View {
    let word: StoredWord
    @ObservedObject var themeStore: ThemeStore
    var width: CGFloat = 360
    var height: CGFloat? = nil
    var useThemeGradient: Bool = false
    var showsBrand: Bool = true
    var link: URL? = nil
    var qrLink: URL? = nil

    private let inset: CGFloat = 20

    private var headerColor: Color { useThemeGradient ? .white : themeStore.secondaryText }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsBrand {
                header
            }

            ShareWordCardView(word: word, themeStore: themeStore, cardWidth: width - inset * 2)

            if showsBrand {
                footer
            }

            if height != nil {
                Spacer(minLength: 0)
            }
        }
        .padding(inset)
        .padding(.top, useThemeGradient ? 36 : 0)
        .frame(width: width, height: height, alignment: .topLeading)
        .background {
            if useThemeGradient {
                LinearGradient(
                    colors: [Self.gradientTop(themeStore), Self.gradientBottom(themeStore)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                themeStore.appBg
            }
        }
        .environmentObject(themeStore)
    }

    private var header: some View {
        HStack(spacing: 8) {
            LanguageFlagView(language: word.fromLanguage, width: 24, height: 17)
            Text(verbatim: "\(word.fromLanguage) → \(word.toLanguage)")
                .font(themeStore.medium(14))
                .foregroundStyle(headerColor)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(verbatim: "droword")
                .font(themeStore.display(17))
                .foregroundStyle(useThemeGradient ? Color.white : themeStore.mainAccentColor)
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            BrandMark(size: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text("Add this word to your dictionary")
                    .font(themeStore.semibold(16))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(link == nil ? "Free in the App Store · Droword" : "Scan the code or tap the link")
                    .font(themeStore.regular(13))
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let link, let qr = QRCodeImage.make((qrLink ?? link).absoluteString) {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .padding(5)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(useThemeGradient ? Color.black.opacity(0.22) : themeStore.mainAccentColor)
        )
    }

    static func gradientTop(_ themeStore: ThemeStore) -> Color {
        switch themeStore.palette {
        case .colorful: return Color(red: 0.29, green: 0.50, blue: 0.77)
        case .duolingo: return Color(red: 0.345, green: 0.800, blue: 0.008)
        case .pixel: return Color(red: 0.839, green: 0.157, blue: 0.157)
        case .glass: return Color(red: 0.0, green: 0.48, blue: 1.0)
        case .custom: return themeStore.mainAccentColor
        }
    }

    static func gradientBottom(_ themeStore: ThemeStore) -> Color {
        switch themeStore.palette {
        case .colorful: return Color(red: 0.76, green: 0.37, blue: 0.51)
        case .duolingo: return Color(red: 0.10, green: 0.54, blue: 0.43)
        case .pixel: return Color(red: 0.055, green: 0.071, blue: 0.141)
        case .glass: return Color(red: 0.69, green: 0.32, blue: 0.87)
        case .custom: return themeStore.accentPink
        }
    }
}

private struct BrandMark: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let icon = UIImage(named: "AppIconClassic") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.white
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
    }
}

enum QRCodeImage {
    static func make(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

extension ShareWordCardView {
    static func tagColor(for tag: String) -> Color {
        switch tag {
        case "Travel", "Suggested": return Color.accentBlue
        case "Movie": return Color.accentPink
        case "Street": return Color.accentPurple
        case "Social media": return Color.accentGold
        case "Basics": return Color.accentGold
        case "Food": return Color.accentGreen
        case "Shopping": return Color.accentPurple
        case "Daily life": return Color.accentRed
        case "Verbs": return Color.accentPink
        default:
            if let custom = TagStore.shared.tags.first(where: { $0.name.caseInsensitiveCompare(tag) == .orderedSame }),
               let color = Color(fromHexString: custom.colorHex) {
                return color
            }
            return Color.gray
        }
    }

    static func renderImage(for word: StoredWord, themeStore: ThemeStore, link: URL? = nil, cardWidth: CGFloat = 360) -> UIImage? {
        let posterWidth = cardWidth
        let view = ShareWordPosterView(
            word: word,
            themeStore: themeStore,
            width: posterWidth,
            height: nil,
            useThemeGradient: false,
            showsBrand: true,
            link: link,
            qrLink: link == nil ? nil : SharedWordLink.url(for: word, compact: true)
        )
        .environmentObject(themeStore)

        let controller = UIHostingController(rootView: view)
        controller.view.backgroundColor = .clear
        controller.safeAreaRegions = SafeAreaRegions()

        let fitted = controller.sizeThatFits(
            in: CGSize(width: posterWidth, height: CGFloat.greatestFiniteMagnitude)
        )
        let size = CGSize(width: posterWidth, height: fitted.height)
        controller.view.bounds = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }
    }
}

#Preview("Poster") {
    let theme = ThemeStore()
    let word = StoredWord(
        word: "la orilla",
        type: "noun",
        translation: "берег",
        example: "Caminamos por la orilla del mar al atardecer.",
        transcription: "la oˈɾiʎa",
        tag: "Travel",
        fromLanguage: "Español",
        toLanguage: "Русский",
        reaction: "🔥"
    )
    return ShareWordPosterView(
        word: word,
        themeStore: theme,
        link: SharedWordLink.url(for: word),
        qrLink: SharedWordLink.url(for: word, compact: true)
    )
    .environmentObject(theme)
}
