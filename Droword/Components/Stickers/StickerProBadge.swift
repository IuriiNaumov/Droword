import SwiftUI

struct StickerProBadge: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.stickerStyle) private var style
    var height: CGFloat = 52

    var body: some View {
        ZStack {
            Capsule().sticker(.purple, unit: height / 60)
            Text("PRO")
                .font(themeStore.display(height * 0.42))
                .tracking(height * 0.05)
                .foregroundStyle(.white)
        }
        .frame(width: height * 1.9, height: height)
        .padding(.trailing, style == .flat ? 0 : height * 0.07)
        .padding(.bottom, style == .flat ? 0 : height * 0.08)
        .overlay(alignment: .topTrailing) {
            TwinklingStar(tone: .gold, size: height * 0.62, angle: 14, duration: 1.6, delay: 0)
                .offset(x: height * 0.26, y: -height * 0.3)
        }
        .overlay(alignment: .bottomLeading) {
            TwinklingStar(tone: .pink, size: height * 0.4, angle: -12, duration: 1.9, delay: 0.5)
                .offset(x: -height * 0.2, y: height * 0.2)
        }
        .overlay(alignment: .topLeading) {
            TwinklingStar(tone: .blue, size: height * 0.24, angle: 0, duration: 1.3, delay: 0.9)
                .offset(x: -height * 0.12, y: -height * 0.16)
        }
        .padding(.horizontal, height * 0.3)
        .padding(.vertical, height * 0.3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("PRO"))
    }
}

private struct TwinklingStar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tone: StickerTone
    let size: CGFloat
    let angle: Double
    let duration: Double
    let delay: Double

    @State private var lit = false

    var body: some View {
        StickerStar(tone: tone, size: size)
            .scaleEffect(reduceMotion ? 1 : (lit ? 1.1 : 0.86))
            .rotationEffect(.degrees(reduceMotion ? angle : angle + (lit ? 8 : -6)))
            .opacity(reduceMotion || lit ? 1 : 0.8)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(
                    .easeInOut(duration: duration)
                        .repeatForever(autoreverses: true)
                        .delay(delay)
                ) {
                    lit = true
                }
            }
    }
}

#Preview {
    VStack(spacing: 24) {
        StickerProBadge()
        StickerProBadge(height: 40)
        ProPillBadge()
        ProPillBadge(prominent: true)
    }
    .padding()
    .environmentObject(ThemeStore())
}
