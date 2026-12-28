import SwiftUI

struct PracticeIllustration: View {
    let accent: Color
    let size: CGFloat
    let px: CGFloat
    let py: CGFloat

    var body: some View {
        ZStack {
            StickerBulb(size: size * 0.68, showsAccents: false)
                .stickerMotion(delay: 0.05)
                .offset(x: px * 0.08, y: py * 0.06)

            StickerCheck(size: size * 0.3)
                .stickerMotion(delay: 0.2, phase: 1.4, amplitude: 1.3)
                .offset(x: size * 0.30 + px * 0.12, y: size * 0.22 + py * 0.06)

            StickerStar(tone: .pink, size: size * 0.15)
                .stickerTwinkle(phase: 0, delay: 0.32)
                .offset(x: size * 0.30 + px * 0.1, y: -size * 0.28 + py * 0.05)

            StickerStar(tone: .blue, size: size * 0.11)
                .stickerTwinkle(phase: 2.1, delay: 0.4)
                .offset(x: -size * 0.32 + px * 0.06, y: -size * 0.18 + py * 0.04)

            StickerStar(tone: .gold, size: size * 0.09)
                .stickerTwinkle(phase: 4.2, delay: 0.48)
                .offset(x: -size * 0.30 + px * 0.05, y: size * 0.26 + py * 0.03)
        }
        .frame(width: size, height: size)
    }
}

#Preview {
    PracticeIllustration(accent: .green, size: 260, px: 0, py: 0)
}
