import SwiftUI

struct ThemeChooseChrome: ViewModifier {
    @EnvironmentObject private var themeStore: ThemeStore

    let accent: Color
    let isCurrent: Bool
    let useDuoChrome: Bool
    let usePixelChrome: Bool
    let useGlass: Bool
    let labelColor: Color

    func body(content: Content) -> some View {
        if useGlass {
            content
                .font(themeStore.bold(17))
                .foregroundStyle(isCurrent ? themeStore.secondaryText : labelColor)
                .padding(.vertical, DesignSpacing.buttonVertical)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: DesignRadius.large, style: .continuous)
                        .fill(isCurrent ? themeStore.secondaryText.opacity(0.25) : accent.opacity(0.28))
                }
                .modifier(GlassCardModifier(isGlass: !isCurrent, cornerRadius: DesignRadius.large))
        } else if useDuoChrome {
            content
                .font(themeStore.bold(17))
                .foregroundStyle(isCurrent ? Color(hex: "#AFAFAF") : .white)
                .padding(.vertical, DesignSpacing.buttonVertical - 2)
                .frame(maxWidth: .infinity)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isCurrent ? Color(hex: "#AFAFAF").opacity(0.55) : darkerShade(of: accent, by: 0.16))
                            .offset(y: 4)
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isCurrent ? Color(hex: "#E5E5E5") : accent)
                    }
                }
                .padding(.bottom, 4)
        } else if usePixelChrome {
            content
                .font(themeStore.bold(17))
                .foregroundStyle(isCurrent ? themeStore.secondaryText : .white)
                .padding(.vertical, DesignSpacing.buttonVertical - 2)
                .frame(maxWidth: .infinity)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 0)
                            .fill(isCurrent ? themeStore.secondaryText.opacity(0.45) : Color(light: "#1C140C", dark: "#000000"))
                            .offset(x: 4, y: 4)
                        RoundedRectangle(cornerRadius: 0)
                            .fill(isCurrent ? Color(hex: "#E5E5E5") : accent)
                            .overlay {
                                RoundedRectangle(cornerRadius: 0)
                                    .strokeBorder(Color(light: "#1C140C", dark: "#F4EBD4"), lineWidth: 2)
                            }
                    }
                }
                .padding(.bottom, 4)
                .padding(.trailing, 4)
        } else {
            content
                .font(themeStore.bold(17))
                .foregroundStyle(.white)
                .padding(.vertical, DesignSpacing.buttonVertical)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: DesignRadius.large, style: .continuous)
                        .fill(isCurrent ? themeStore.secondaryText.opacity(0.4) : accent)
                }
        }
    }
}
