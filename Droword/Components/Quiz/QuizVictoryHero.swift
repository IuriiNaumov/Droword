import SwiftUI

struct QuizVictoryHero: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let correct: Int
    let total: Int
    let isActive: Bool
    var onCountFinished: () -> Void = {}
    var windStart: Date = .now
    var tugStart: Date? = nil
    var prizeScale: CGFloat = 1
    var prizeBlur: CGFloat = 0
    var prizeOffsetY: CGFloat = 0
    var introBurst: Int = 0
    var onPrizeFrame: (CGRect) -> Void = { _ in }

    @State private var landed = false
    @State private var burst = false
    @State private var shownCorrect = 0
    @State private var showPercent = false
    @State private var started = false

    private var percentage: Int {
        total > 0 ? Int(round(Double(correct) / Double(total) * 100)) : 0
    }

    private var prize: VictoryPrize { VictoryPrize(correct: correct, total: total) }

    private var isBig: Bool { percentage >= 70 }

    private var scoreColor: Color {
        switch percentage {
        case 70...: return themeStore.successStrong
        case 40..<70: return themeStore.accentGold
        default: return themeStore.mainAccentColor
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                burstStars
                    .offset(y: prize == .trophy ? 0 : 30)
                Color.clear
                    .frame(width: WindMedal.size.width * 0.84, height: WindMedal.size.height * 0.84)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(QuizVictoryHero.space)) } action: { onPrizeFrame($0) }
                VictoryPrizeView(prize: prize, start: windStart, tugStart: tugStart, moving: !reduceMotion)
                    .scaleEffect(prizeScale, anchor: QuizVictoryHero.zoomAnchor)
                    .blur(radius: prizeBlur)
                    .offset(y: prizeOffsetY)
                StarBurst(trigger: introBurst, radius: 170, starSize: 26, ringColor: themeStore.mainAccentColor)
                    .offset(y: prizeOffsetY + (prize == .trophy ? 0 : 47))
            }
            .frame(height: 240)

            VStack(spacing: 8) {
                Text("\(shownCorrect)/\(total)")
                    .font(themeStore.display(52))
                    .foregroundStyle(themeStore.mainText)
                    .contentTransition(.numericText(value: Double(shownCorrect)))
                    .monospacedDigit()

                Text("\(percentage)%")
                    .font(themeStore.bold(15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(scoreColor))
                    .scaleEffect(showPercent ? 1 : 0.3)
                    .opacity(showPercent ? 1 : 0)
            }
            .opacity(landed ? 1 : 0)
        }
        .onAppear { if isActive { start() } }
        .onChange(of: isActive) { _, active in if active { start() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(correct) of \(total) correct, \(percentage)%"))
    }

    static let space = "victoryFinish"
    static let zoomAnchor = UnitPoint(x: 0.5, y: 0.7)

    private var burstStars: some View {
        ZStack {
            ForEach(VictoryStar.samples) { star in
                StickerStar(tone: star.tone, size: star.size)
                    .rotationEffect(.degrees(burst ? star.turn : 0))
                    .offset(
                        x: burst ? cos(star.angle) * star.distance : 0,
                        y: burst ? sin(star.angle) * star.distance : 0
                    )
                    .scaleEffect(burst ? 1 : 0.1)
                    .opacity(burst ? 1 : 0)
            }
        }
        .allowsHitTesting(false)
    }

    private func start() {
        guard !started else { return }
        started = true

        if reduceMotion {
            landed = true
            burst = true
            shownCorrect = correct
            showPercent = true
            Haptics.success()
            SoundFX.result(percentage: percentage).play()
            onCountFinished()
            return
        }

        Task { @MainActor in
            withAnimation(.spring(response: 0.48, dampingFraction: 0.52)) {
                landed = true
            }
            try? await Task.sleep(for: .milliseconds(300))
            Haptics.victoryLanding(big: isBig)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) {
                burst = true
            }

            try? await Task.sleep(for: .milliseconds(250))
            if correct > 0 {
                let step = max(45, min(110, 900 / correct))
                for value in 1...correct {
                    withAnimation(.snappy(duration: 0.18)) {
                        shownCorrect = value
                    }
                    Haptics.victoryCount(step: value, of: correct)
                    try? await Task.sleep(for: .milliseconds(step))
                }
            }

            withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                showPercent = true
            }
            if isBig { Haptics.victoryFinale() } else { Haptics.success() }
            SoundFX.result(percentage: percentage).play()
            onCountFinished()
        }
    }
}

private struct VictoryStar: Identifiable {
    let id: Int
    let tone: StickerTone
    let angle: Double
    let distance: CGFloat
    let size: CGFloat
    let turn: Double

    static let samples: [VictoryStar] = {
        let tones: [StickerTone] = [.gold, .pink, .blue, .green, .purple, .gold, .pink, .blue, .gold, .green]
        return tones.enumerated().map { index, tone in
            let angle = (Double(index) / Double(tones.count)) * 2 * .pi - .pi / 2 + (index.isMultiple(of: 2) ? 0.12 : -0.1)
            let distance: CGFloat = index.isMultiple(of: 2) ? 112 : 92
            let size: CGFloat = index.isMultiple(of: 3) ? 32 : 22
            return VictoryStar(id: index, tone: tone, angle: angle, distance: distance, size: size, turn: index.isMultiple(of: 2) ? 30 : -25)
        }
    }()
}

#Preview {
    QuizVictoryHero(correct: 9, total: 10, isActive: true)
        .padding()
        .environmentObject(ThemeStore())
}
