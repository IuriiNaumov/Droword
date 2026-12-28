import SwiftUI

struct ThemePreviewCard<Accessory: View>: View {
    let palette: ThemeStore.Palette
    let colors: ThemeStore.PreviewColors
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        let c = colors
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Circle()
                    .fill(c.mainAccentColor.opacity(0.22))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "person")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(c.mainAccentColor)
                    )

                VStack(alignment: .leading, spacing: 6) {
                    Capsule().fill(c.mainText.opacity(0.35)).frame(width: 96, height: 8)
                    Capsule().fill(c.secondaryText.opacity(0.3)).frame(width: 64, height: 6)
                }
                Spacer(minLength: 0)
                accessory()
            }

            lessonSkeleton
            beyondSkeleton
            wordSkeleton
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .top)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .fill(c.appBg)
                if c.isGlass {
                    glassWash
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .stroke(stroke, lineWidth: 1.5)
        }
    }

    private var stroke: Color {
        palette == .colorful ? Color("AccentPurple") : colors.mainAccentColor
    }

    private var blockRadius: CGFloat {
        colors.isPixel ? 0 : (colors.isDuolingo ? 16 : DesignRadius.large)
    }

    private var glassWash: some View {
        ZStack {
            Circle()
                .fill(Color(hex: "#9BB7E8"))
                .frame(width: 160, height: 160)
                .blur(radius: 36)
                .offset(x: -90, y: -30)
            Circle()
                .fill(Color(hex: "#007AFF").opacity(0.38))
                .frame(width: 140, height: 140)
                .blur(radius: 40)
                .offset(x: 100, y: 70)
            Circle()
                .fill(Color(hex: "#E8F1FF"))
                .frame(width: 180, height: 180)
                .blur(radius: 28)
                .offset(x: 20, y: 220)
        }
        .allowsHitTesting(false)
    }

    private var lessonSkeleton: some View {
        let c = colors
        let buttonRadius: CGFloat = c.isPixel ? 0 : (c.isDuolingo ? 12 : 14)
        return VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(c.mainAccentColor.opacity(0.5)).frame(width: 44, height: 6)
            Capsule().fill(c.mainText.opacity(0.32)).frame(width: 150, height: 10)
                .padding(.top, 9)
            Capsule().fill(c.secondaryText.opacity(0.25)).frame(width: 92, height: 6)
                .padding(.top, 7)
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: buttonRadius, style: .continuous)
                    .fill(c.mainAccentColor)
                    .frame(height: 40)
                    .overlay {
                        Capsule().fill(Color.white.opacity(0.7)).frame(width: 70, height: 6)
                    }
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(block)
    }

    private var beyondSkeleton: some View {
        let c = colors
        return VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { index in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: c.isPixel ? 0 : 8, style: .continuous)
                        .fill(c.mainAccentColor.opacity(0.18))
                        .frame(width: 26, height: 26)
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(c.mainText.opacity(0.3)).frame(width: [84, 64, 76][index], height: 7)
                        Capsule().fill(c.secondaryText.opacity(0.22)).frame(width: [120, 96, 108][index], height: 5)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(c.secondaryText.opacity(0.5))
                }
                .frame(height: 44)
                if index < 2 {
                    Rectangle().fill(c.secondaryText.opacity(0.14)).frame(height: 1)
                        .padding(.leading, 38)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(block)
    }

    private var wordSkeleton: some View {
        let c = colors
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(c.accentBlue.opacity(0.3)).frame(width: 46, height: 14)
                Capsule().fill(c.mainText.opacity(0.32)).frame(width: 120, height: 11)
                    .padding(.top, 12)
                Capsule().fill(c.secondaryText.opacity(0.28)).frame(width: 110, height: 6)
                    .padding(.top, 9)
            }
            Spacer(minLength: 0)
            Capsule().fill(c.mainAccentColor.opacity(0.4)).frame(width: 26, height: 6)
                .padding(.top, 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(block)
    }

    private var block: some View {
        let c = colors
        let radius = blockRadius
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(c.isGlass ? Color.clear : c.cardBg)
            .modifier(GlassCardModifier(isGlass: c.isGlass, cornerRadius: radius))
            .overlay {
                if c.isPixel {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(c.mainText, lineWidth: 2)
                }
            }
    }
}

extension ThemePreviewCard where Accessory == EmptyView {
    init(palette: ThemeStore.Palette, colors: ThemeStore.PreviewColors) {
        self.init(palette: palette, colors: colors) { EmptyView() }
    }
}

#Preview {
    ThemePreviewCard(palette: .duolingo, colors: ThemeStore.previewColors(for: .duolingo))
        .padding(28)
}
