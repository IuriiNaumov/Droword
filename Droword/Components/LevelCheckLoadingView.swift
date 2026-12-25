import SwiftUI

struct LevelCheckLoadingView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let levels = ["A1", "A2", "B1", "B2", "C1", "C2"]
    private static let stepDuration: TimeInterval = 0.55
    private static let start = Date()

    @State private var lineIndex = 0

    private var lines: [String] {
        [
            String(localized: "Picking questions for you…"),
            String(localized: "Mixing easy and tricky ones…"),
            String(localized: "Almost ready…")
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
        Sparkle(tone: .gold, size: 30, x: -132, y: -96, phase: 0.0),
        Sparkle(tone: .pink, size: 22, x: 134, y: -108, phase: 0.4),
        Sparkle(tone: .blue, size: 18, x: -140, y: 40, phase: 0.75),
        Sparkle(tone: .green, size: 20, x: 140, y: 24, phase: 0.2)
    ]

    var body: some View {
        VStack(spacing: 32) {
            Group {
                if reduceMotion {
                    ladder(active: 2, time: nil)
                } else {
                    TimelineView(.animation) { context in
                        let elapsed = context.date.timeIntervalSince(Self.start)
                        ladder(active: Int(elapsed / Self.stepDuration) % Self.levels.count, time: elapsed)
                    }
                }
            }
            .frame(width: 280, height: 220)
            .accessibilityHidden(true)

            Text(lines[lineIndex])
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .storyShimmer(active: !reduceMotion)
                .id(lineIndex)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await rotateLines() }
        .task { await stepTicks() }
    }

    private func ladder(active: Int, time: TimeInterval?) -> some View {
        let barWidth: CGFloat = 34
        let accent = themeStore.mainAccentColor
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

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Self.levels.indices, id: \.self) { index in
                    let reached = index <= active
                    let isTop = index == active
                    let local = time.map { ($0.truncatingRemainder(dividingBy: Self.stepDuration)) / Self.stepDuration } ?? 1
                    let pop = isTop ? 1 + 0.12 * sin(min(local * 2, 1) * .pi) : 1
                    VStack(spacing: 6) {
                        StickerStar(tone: .gold, size: 22)
                            .opacity(isTop ? 1 : 0)
                            .offset(y: isTop ? -4 * sin(local * .pi) : 6)
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(reached ? accent : accent.opacity(0.14))
                            .frame(width: barWidth, height: 34 + CGFloat(index) * 22)
                            .scaleEffect(x: 1, y: pop, anchor: .bottom)
                        Text(verbatim: Self.levels[index])
                            .font(themeStore.semibold(13))
                            .foregroundStyle(isTop ? accent : themeStore.secondaryText)
                    }
                }
            }
        }
    }

    private func rotateLines() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                lineIndex = (lineIndex + 1) % lines.count
            }
        }
    }

    private func stepTicks() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            let elapsed = Date().timeIntervalSince(Self.start)
            let next = (floor(elapsed / Self.stepDuration) + 1) * Self.stepDuration
            try? await Task.sleep(for: .seconds(next - elapsed))
            guard !Task.isCancelled else { return }
            Haptics.sparkleTick()
        }
    }
}

#Preview {
    LevelCheckLoadingView()
        .environmentObject(ThemeStore())
}
