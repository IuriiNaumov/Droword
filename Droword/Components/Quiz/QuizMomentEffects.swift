import SwiftUI

struct OnFireBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var played = false

    var body: some View {
        GeometryReader { geo in
            let origin = CGPoint(x: geo.size.width - 56, y: 22)
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                StreakFireStyle.red.opacity(played ? 0 : 0.42),
                                Color(hex: "#FF9F0A").opacity(played ? 0 : 0.16),
                                .clear
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: played ? 320 : 24
                        )
                    )
                    .frame(width: 640, height: 640)
                    .position(origin)

                if !reduceMotion {
                    ForEach(OnFireEmber.samples) { ember in
                        Circle()
                            .fill(ember.gold ? Color(hex: "#FF9F0A") : StreakFireStyle.red)
                            .frame(width: ember.size, height: ember.size)
                            .position(
                                x: origin.x + (played ? ember.dx : 0),
                                y: origin.y + (played ? ember.dy : 0)
                            )
                            .scaleEffect(played ? 0.25 : 1)
                            .opacity(played ? 0 : 1)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.68)) {
                played = true
            }
        }
    }
}

private struct OnFireEmber: Identifiable {
    let id: Int
    let dx: CGFloat
    let dy: CGFloat
    let size: CGFloat
    let gold: Bool

    static let samples: [OnFireEmber] = [
        OnFireEmber(id: 0, dx: -36, dy: 28, size: 11, gold: false),
        OnFireEmber(id: 1, dx: -92, dy: 64, size: 8, gold: true),
        OnFireEmber(id: 2, dx: -150, dy: 18, size: 7, gold: false),
        OnFireEmber(id: 3, dx: -24, dy: 118, size: 9, gold: true),
        OnFireEmber(id: 4, dx: -188, dy: 86, size: 6, gold: false),
        OnFireEmber(id: 5, dx: -110, dy: 148, size: 8, gold: true),
        OnFireEmber(id: 6, dx: -230, dy: 36, size: 5, gold: false),
        OnFireEmber(id: 7, dx: -64, dy: 186, size: 7, gold: false),
        OnFireEmber(id: 8, dx: -168, dy: 160, size: 6, gold: true),
        OnFireEmber(id: 9, dx: 8, dy: 78, size: 8, gold: true)
    ]
}

struct PracticeFinishBurstView: View {
    var accent: Color
    var message: String
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var themeStore: ThemeStore
    @State private var revealed = 0
    @State private var raysOn = false
    @State private var slam = false
    @State private var burst = false
    @State private var ringWave = 0
    @State private var exiting = false
    @State private var didFinish = false
    @State private var start = Date()

    private var characters: [Character] { Array(message) }

    private var readsRightToLeft: Bool {
        message.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFEFF:
                return true
            default:
                return false
            }
        }
    }

    var body: some View {
        ZStack {
            accent.ignoresSafeArea()

            rays
            rings
            finishSparkles
            letters
                .scaleEffect(exiting ? 1.5 : (slam ? 1 : 1.08))
                .opacity(exiting ? 0 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear(perform: play)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(message))
    }

    private var rays: some View {
        TimelineView(.animation(paused: reduceMotion || !raysOn)) { timeline in
            let turn = reduceMotion ? 0 : timeline.date.timeIntervalSince(start) * 18
            ZStack {
                ForEach(0..<16, id: \.self) { index in
                    FinishRay()
                        .fill(Color.white.opacity(index.isMultiple(of: 2) ? 0.14 : 0.06))
                        .rotationEffect(.degrees(Double(index) * 22.5))
                }
            }
            .frame(width: 900, height: 900)
            .rotationEffect(.degrees(turn))
            .mask(RadialGradient(colors: [.black, .black.opacity(0.5), .clear], center: .center, startRadius: 40, endRadius: 420))
        }
        .scaleEffect(raysOn ? 1 : 0.2)
        .opacity(raysOn ? 1 : 0)
        .allowsHitTesting(false)
    }

    private var rings: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(Color.white.opacity(0.55), lineWidth: index == 0 ? 6 : 3)
                    .frame(width: 120, height: 120)
                    .scaleEffect(ringWave > index ? 5.5 : 0.3)
                    .opacity(ringWave > index ? 0 : (ringWave == index ? 0.9 : 0))
                    .animation(.easeOut(duration: 0.9).delay(Double(index) * 0.12), value: ringWave)
            }
        }
        .allowsHitTesting(false)
    }

    private var letters: some View {
        HStack(spacing: 0) {
            ForEach(Array(characters.enumerated()), id: \.offset) { index, character in
                let shown = index < revealed
                Text(character == " " ? "\u{00A0}" : String(character))
                    .font(themeStore.display(56))
                    .foregroundStyle(.white)
                    .scaleEffect(shown ? 1 : 2.4)
                    .rotationEffect(.degrees(shown ? 0 : (index.isMultiple(of: 2) ? -18 : 14)))
                    .offset(y: shown ? 0 : -60)
                    .opacity(shown ? 1 : 0)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .shadow(color: .black.opacity(0.12), radius: 0, y: 4)
        .environment(\.layoutDirection, readsRightToLeft ? .rightToLeft : .leftToRight)
        .animation(.spring(response: 0.34, dampingFraction: 0.55), value: revealed)
        .padding(.horizontal, 24)
    }

    private var finishSparkles: some View {
        ZStack {
            ForEach(FinishSparkle.samples) { sparkle in
                StickerStar(tone: sparkle.tone, size: sparkle.size)
                    .rotationEffect(.degrees(burst ? sparkle.turn : 0))
                    .scaleEffect(burst ? 1 : 0.1)
                    .modifier(FinishSparkleDrift(active: burst && !reduceMotion, seed: sparkle.id))
                    .offset(
                        x: burst ? cos(sparkle.angle) * sparkle.distance : 0,
                        y: burst ? sin(sparkle.angle) * sparkle.distance : 0
                    )
                    .opacity(burst && !exiting ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.62).delay(sparkle.delay), value: burst)
                    .animation(.easeOut(duration: 0.3), value: exiting)
            }
        }
        .allowsHitTesting(false)
    }

    private func play() {
        let count = characters.count
        start = Date()
        Task { @MainActor in
            if reduceMotion {
                revealed = count
                raysOn = true
                slam = true
                burst = true
                Haptics.success()
                try? await Task.sleep(for: .milliseconds(900))
                finish()
                return
            }

            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { raysOn = true }
            try? await Task.sleep(for: .milliseconds(120))

            let step = max(55, min(95, 700 / max(count, 1)))
            for index in 0..<count {
                guard !didFinish else { return }
                revealed = index + 1
                if characters[index] != " " { Haptics.sparkleTick() }
                try? await Task.sleep(for: .milliseconds(step))
            }

            try? await Task.sleep(for: .milliseconds(120))
            guard !didFinish else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.42)) { slam = true }
            Haptics.victorySlam()
            ringWave = 1
            burst = true
            try? await Task.sleep(for: .milliseconds(120))
            ringWave = 3

            try? await Task.sleep(for: .milliseconds(1250))
            guard !didFinish else { return }
            Haptics.splashExit()
            withAnimation(.easeIn(duration: 0.32)) { exiting = true }
            try? await Task.sleep(for: .milliseconds(260))
            finish()
        }
    }

    private func finish() {
        guard !didFinish else { return }
        didFinish = true
        onFinished()
    }
}

private struct FinishRay: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = max(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-5), endAngle: .degrees(5), clockwise: false)
        path.closeSubpath()
        return path
    }
}

private struct FinishSparkleDrift: ViewModifier {
    let active: Bool
    let seed: Int
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: up ? -8 : 0)
            .onChange(of: active, initial: true) { _, isActive in
                guard isActive else { return }
                let duration = 1.1 + Double(seed % 4) * 0.15
                withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true).delay(0.5)) {
                    up = true
                }
            }
    }
}

private struct FinishSparkle: Identifiable {
    let id: Int
    let tone: StickerTone
    let angle: Double
    let distance: CGFloat
    let size: CGFloat
    let delay: Double
    let turn: Double

    static let samples: [FinishSparkle] = {
        let tones: [StickerTone] = [.gold, .pink, .green, .gold, .pink, .green, .gold, .pink, .gold, .green, .gold, .pink]
        return tones.enumerated().map { index, tone in
            let angle = Double(index) / Double(tones.count) * 2 * .pi + (index.isMultiple(of: 2) ? 0.15 : -0.1)
            let far = index.isMultiple(of: 3)
            return FinishSparkle(
                id: index,
                tone: tone,
                angle: angle,
                distance: far ? 185 : (index.isMultiple(of: 2) ? 150 : 125),
                size: far ? 54 : (index.isMultiple(of: 2) ? 36 : 26),
                delay: Double(index % 4) * 0.03,
                turn: index.isMultiple(of: 2) ? 24 : -20
            )
        }
    }()
}

#Preview("Finish burst") {
    PracticeFinishBurstView(accent: Color("AccentBlue"), message: "Well done") {}
        .environmentObject(ThemeStore())
}
