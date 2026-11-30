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

            HStack(spacing: 10) {
                miniCard
                miniCard
            }

            HStack {
                Capsule().fill(c.mainText.opacity(0.2)).frame(width: 72, height: 8)
                Spacer()
                Capsule()
                    .fill(c.cardBg.opacity(0.95))
                    .frame(width: 52, height: 30)
                    .overlay(alignment: .trailing) {
                        Circle()
                            .fill(c.mainAccentColor)
                            .padding(3)
                    }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(plate)

            wordCard(muted: false)
            wordCard(muted: true)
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

    private var miniCard: some View {
        let c = colors
        let radius = blockRadius
        return Color.clear
            .frame(height: 64)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(c.isGlass ? Color.clear : c.cardBg.opacity(c.isDuolingo || c.isPixel ? 1 : 0.72))
            }
            .modifier(GlassCardModifier(isGlass: c.isGlass, cornerRadius: radius))
            .overlay {
                if c.isPixel {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(c.mainText, lineWidth: 2)
                }
            }
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 6) {
                    Capsule().fill(c.mainText.opacity(0.28)).frame(width: 40, height: 6)
                    Capsule().fill(c.secondaryText.opacity(0.25)).frame(width: 56, height: 5)
                }
                .padding(.leading, 14)
            }
    }

    private var plate: some View {
        let c = colors
        let radius = blockRadius
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(c.isGlass ? Color.clear : c.cardBg.opacity(c.isDuolingo || c.isPixel ? 1 : 0.55))
            .modifier(GlassCardModifier(isGlass: c.isGlass, cornerRadius: radius))
            .overlay {
                if c.isPixel {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(c.mainText, lineWidth: 2)
                }
            }
    }

    private func wordCard(muted: Bool) -> some View {
        let c = colors
        let radius: CGFloat = c.isPixel ? 0 : (c.isDuolingo ? 16 : 22)
        return VStack(alignment: .leading, spacing: 8) {
            Capsule()
                .fill(c.mainAccentColor.opacity(muted ? 0.25 : 0.45))
                .frame(width: muted ? 48 : 56, height: 7)
            Text(muted ? "Ephemeral" : "Serendipity")
                .font(c.bold(16))
                .foregroundStyle(c.mainText.opacity(muted ? 0.55 : 1))
            Text(muted ? "…" : "Счастливая случайность")
                .font(c.regular(12))
                .foregroundStyle(c.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(c.isGlass ? Color.clear : c.cardBg.opacity(muted ? 0.85 : 1))
        )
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
