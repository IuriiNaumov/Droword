import SwiftUI

struct QuizVictoryHero: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let correct: Int
    let total: Int
    let isActive: Bool
    var onCountFinished: () -> Void = {}

    @State private var landed = false
    @State private var burst = false
    @State private var shownCorrect = 0
    @State private var showPercent = false
    @State private var started = false
    @State private var raysStart = Date()

    private var percentage: Int {
        total > 0 ? Int(round(Double(correct) / Double(total) * 100)) : 0
    }

    private var art: StickerArt {
        switch percentage {
        case 100: return .crown
        case 70...: return .trophy
        case 40..<70: return .medal
        default: return .brain
        }
    }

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
                rays
                burstStars
                StickerIcon(art: art, size: 128)
                    .scaleEffect(landed ? 1 : 0.2)
                    .rotationEffect(.degrees(landed ? 0 : -24))
                    .offset(y: landed ? 0 : -160)
                    .opacity(landed ? 1 : 0)
                    .modifier(IdleFloat(active: landed && !reduceMotion))
            }
            .frame(height: 230)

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

    private var rays: some View {
        TimelineView(.animation(paused: reduceMotion || !landed)) { timeline in
            let turn = reduceMotion ? 0 : timeline.date.timeIntervalSince(raysStart) * 14
            ZStack {
                ForEach(0..<12, id: \.self) { index in
                    RayWedge()
                        .fill(scoreColor.opacity(index.isMultiple(of: 2) ? 0.16 : 0.07))
                        .rotationEffect(.degrees(Double(index) * 30))
                }
            }
            .frame(width: 300, height: 300)
            .rotationEffect(.degrees(turn))
            .mask(RadialGradient(colors: [.black, .black.opacity(0.6), .clear], center: .center, startRadius: 30, endRadius: 150))
        }
        .scaleEffect(landed ? 1 : 0.4)
        .opacity(landed ? 1 : 0)
        .allowsHitTesting(false)
    }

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
        raysStart = Date()

        if reduceMotion {
            landed = true
            burst = true
            shownCorrect = correct
            showPercent = true
            Haptics.success()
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
            onCountFinished()
        }
    }
}

private struct RayWedge: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = max(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-7), endAngle: .degrees(7), clockwise: false)
        path.closeSubpath()
        return path
    }
}

private struct IdleFloat: ViewModifier {
    let active: Bool
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: up ? -6 : 0)
            .onChange(of: active, initial: true) { _, isActive in
                guard isActive else { return }
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true).delay(0.6)) {
                    up = true
                }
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
