import SwiftUI

struct PackDealingView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var icon: String = "rectangle.stack"

    private static let cardCount = 5
    private static let dealGap: TimeInterval = 0.55
    private static let flight: TimeInterval = 0.45
    private static let clearDelay: TimeInterval = 0.4
    private static let clearDuration: TimeInterval = 0.5
    private static var cycle: TimeInterval {
        Double(cardCount) * dealGap + clearDelay + clearDuration
    }

    private static let tilts: [Double] = [-9, 6, -4, 8, -2]
    private static let shifts: [CGSize] = [
        CGSize(width: -10, height: 6), CGSize(width: 9, height: 2), CGSize(width: -5, height: -3),
        CGSize(width: 7, height: -6), CGSize(width: 0, height: -9)
    ]

    @State private var start = Date()
    @State private var lineIndex = 0

    private var lines: [String] {
        [
            String(localized: "Putting the pack together…"),
            String(localized: "Writing an example for each word…"),
            String(localized: "Checking every card…")
        ]
    }

    private struct Sparkle {
        let tone: StickerTone
        let size: CGFloat
        let x: CGFloat
        let y: CGFloat
        let phase: Double
    }

    private let sparkles: [Sparkle] = [
        Sparkle(tone: .gold, size: 28, x: -128, y: -84, phase: 0.0),
        Sparkle(tone: .pink, size: 22, x: 126, y: -96, phase: 0.45),
        Sparkle(tone: .blue, size: 16, x: -136, y: 58, phase: 0.7),
        Sparkle(tone: .green, size: 20, x: 132, y: 46, phase: 0.2)
    ]

    var body: some View {
        VStack(spacing: 28) {
            Group {
                if reduceMotion {
                    table(time: nil)
                } else {
                    TimelineView(.animation) { context in
                        table(time: context.date.timeIntervalSince(start))
                    }
                }
            }
            .frame(width: 300, height: 220)
            .accessibilityHidden(true)

            Text(lines[lineIndex])
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .storyShimmer(active: !reduceMotion)
                .id(lineIndex)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
        .onAppear { start = Date() }
        .task { await rotateLines() }
        .task { await landingTicks() }
    }

    private var tints: [Color] {
        [themeStore.mainAccentColor, themeStore.accentPink, themeStore.accentGold, themeStore.accentGreen, themeStore.iconBlue]
    }

    private func table(time: TimeInterval?) -> some View {
        let local = time.map { $0.truncatingRemainder(dividingBy: Self.cycle) }
        let clearStart = Double(Self.cardCount) * Self.dealGap + Self.clearDelay
        let clear = local.map { Self.clamp(($0 - clearStart) / Self.clearDuration) } ?? 0
        let clearEase = clear * clear

        return ZStack {
            ForEach(sparkles.indices, id: \.self) { i in
                let s = sparkles[i]
                let twinkle = time.map { 0.5 + 0.5 * sin(($0 / 1.1 + s.phase) * .pi * 2) } ?? 1
                StickerStar(tone: s.tone, size: s.size)
                    .scaleEffect(0.6 + 0.4 * twinkle)
                    .rotationEffect(.degrees(twinkle * 18 - 9))
                    .opacity(0.35 + 0.65 * twinkle)
                    .offset(x: s.x, y: s.y)
            }

            Ellipse()
                .fill(themeStore.mainText.opacity(0.06))
                .frame(width: 170, height: 22)
                .offset(y: 70)

            ForEach(0..<Self.cardCount, id: \.self) { index in
                let progress = local.map { Self.clamp(($0 - Double(index) * Self.dealGap) / Self.flight) } ?? (index < 3 ? 1 : 0)
                let landed = Self.backOut(progress)
                let away = 1 - landed
                let shift = Self.shifts[index]
                card(index: index, isTop: index == Self.cardCount - 1)
                    .rotationEffect(.degrees(Self.tilts[index] + away * 28))
                    .offset(
                        x: shift.width + away * 150,
                        y: shift.height + away * 260 - clearEase * 46
                    )
                    .scaleEffect(1 - clearEase * 0.12)
                    .opacity(progress > 0 ? 1 - clearEase : 0)
            }
        }
    }

    private func card(index: Int, isTop: Bool) -> some View {
        let tint = tints[index % tints.count]
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(tint)
                    .frame(width: 74, height: 12)
                Spacer(minLength: 0)
                if isTop {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                } else {
                    HStack(spacing: 2) {
                        ForEach([6.0, 11.0, 7.0], id: \.self) { height in
                            Capsule()
                                .fill(tint.opacity(0.7))
                                .frame(width: 3, height: height)
                        }
                    }
                }
            }
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(themeStore.secondaryText.opacity(0.25))
                .frame(width: 104, height: 9)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(themeStore.secondaryText.opacity(0.15))
                .frame(width: 128, height: 8)
        }
        .padding(16)
        .frame(width: 164, height: 104, alignment: .topLeading)
        .cleanCard(themeStore: themeStore)
        .overlay(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .stroke(tint.opacity(0.35), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.08), radius: 10, y: 5)
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private static func backOut(_ x: Double) -> Double {
        let c1 = 1.70158
        let c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }

    private func rotateLines() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                lineIndex = (lineIndex + 1) % lines.count
            }
        }
    }

    private func landingTicks() async {
        guard !reduceMotion else { return }
        let landings = (0..<Self.cardCount).map { Double($0) * Self.dealGap + Self.flight * 0.7 }
        while !Task.isCancelled {
            let local = Date().timeIntervalSince(start).truncatingRemainder(dividingBy: Self.cycle)
            let wait = landings.first { $0 > local }.map { $0 - local } ?? (Self.cycle - local + landings[0])
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            Haptics.sparkleTick()
        }
    }
}

#Preview {
    PackDealingView(icon: "figure.walk")
        .environmentObject(ThemeStore())
}
