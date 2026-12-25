import SwiftUI

struct StoryWritingView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let words: [String]
    let line: String

    @State private var shown = 0

    var body: some View {
        VStack(spacing: 28) {
            FlippingBook(animated: !reduceMotion)
                .frame(width: 280, height: 190)

            if !words.isEmpty {
                FlowLayout(spacing: 8, centered: true) {
                    ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                        chip(word)
                            .opacity(index < shown ? 1 : 0)
                            .blur(radius: index < shown ? 0 : 6)
                            .offset(y: index < shown ? 0 : 6)
                    }
                }
                .frame(width: 280)
            }

            Text(line)
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DesignSpacing.screenInset)
                .storyShimmer(active: !reduceMotion)
                .id(line)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await revealWords() }
        .task { await pageTicks() }
    }

    private func chip(_ word: String) -> some View {
        Text(word)
            .font(themeStore.semibold(15))
            .foregroundStyle(Color("AccentGold"))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color("AccentGold").opacity(0.12)))
    }

    private func revealWords() async {
        guard !reduceMotion else {
            shown = words.count
            return
        }
        for index in words.indices {
            try? await Task.sleep(for: .milliseconds(index == 0 ? 300 : 450))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.45)) {
                shown = index + 1
            }
        }
    }

    private func pageTicks() async {
        guard !reduceMotion else { return }
        let cycle = FlippingBook.period
        let landing = FlippingBook.flipDuration * 0.9
        while !Task.isCancelled {
            let elapsed = Date().timeIntervalSince(FlippingBook.start)
            let base = floor(elapsed / cycle) * cycle + landing
            let next = base > elapsed ? base : base + cycle
            try? await Task.sleep(for: .seconds(next - elapsed))
            guard !Task.isCancelled else { return }
            Haptics.sparkleTick()
        }
    }
}

private struct FlippingBook: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let animated: Bool

    static let start = Date()
    static let period: TimeInterval = 1.4
    static let flipDuration: TimeInterval = 0.9

    private let pageWidth: CGFloat = 104
    private let pageHeight: CGFloat = 136
    private let leftLines: [CGFloat] = [0.8, 0.95, 0.7, 0.9, 0.5]
    private let rightLines: [CGFloat] = [0.9, 0.75, 0.95, 0.6, 0.85]

    private var paper: Color { Color(light: "#FFFFFF", dark: "#2C2B36") }
    private var stackEdge: Color { Color(light: "#EEEAF8", dark: "#24232D") }
    private var stackDeep: Color { Color(light: "#DED8F0", dark: "#1C1B24") }

    private struct Sparkle {
        let tone: StickerTone
        let size: CGFloat
        let x: CGFloat
        let y: CGFloat
        let phase: Double
    }

    private let sparkles: [Sparkle] = [
        Sparkle(tone: .gold, size: 32, x: -128, y: -64, phase: 0.0),
        Sparkle(tone: .pink, size: 24, x: 124, y: -76, phase: 0.35),
        Sparkle(tone: .blue, size: 20, x: -116, y: 62, phase: 0.7),
        Sparkle(tone: .gold, size: 22, x: 130, y: 48, phase: 0.15),
        Sparkle(tone: .purple, size: 16, x: 6, y: -94, phase: 0.55)
    ]

    var body: some View {
        if animated {
            TimelineView(.animation) { context in
                scene(time: context.date.timeIntervalSince(Self.start))
            }
        } else {
            scene(time: nil)
        }
    }

    private func scene(time: TimeInterval?) -> some View {
        let progress = flipProgress(time)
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
                .fill(Color.black.opacity(0.10))
                .frame(width: pageWidth * 2 + 40, height: 26)
                .blur(radius: 6)
                .offset(y: pageHeight / 2 + 14)

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(darkerShade(of: themeStore.mainAccentColor, by: 0.28))
                    .frame(width: pageWidth * 2 + 18, height: pageHeight + 18)
                    .offset(y: 10)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(themeStore.mainAccentColor)
                    .frame(width: pageWidth * 2 + 18, height: pageHeight + 14)
                    .offset(y: 4)

                HStack(spacing: 0) {
                    side(lines: leftLines, leading: true)
                    side(lines: rightLines, leading: false)
                }

                if let progress {
                    turningPage(progress: progress)
                        .offset(x: pageWidth / 2)
                }
            }
            .rotation3DEffect(.degrees(28), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        }
    }

    private func side(lines: [CGFloat], leading: Bool) -> some View {
        ZStack {
            CurvedPage(leading: leading).fill(stackDeep).offset(y: 6)
            CurvedPage(leading: leading).fill(stackEdge).offset(y: 3)
            page(lines: lines, leading: leading)
        }
        .frame(width: pageWidth, height: pageHeight)
    }

    private func page(lines: [CGFloat], leading: Bool) -> some View {
        CurvedPage(leading: leading)
            .fill(paper)
            .overlay {
                LinearGradient(
                    colors: [Color.black.opacity(0.13), .clear],
                    startPoint: leading ? .trailing : .leading,
                    endPoint: leading ? UnitPoint(x: 0.72, y: 0.5) : UnitPoint(x: 0.28, y: 0.5)
                )
                .clipShape(CurvedPage(leading: leading))
            }
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(lines.indices, id: \.self) { i in
                        Capsule()
                            .fill(Color.primary.opacity(0.12))
                            .frame(width: (pageWidth - 34) * lines[i], height: 6)
                    }
                }
                .padding(.top, 24)
                .padding(.leading, leading ? 14 : 20)
            }
            .frame(width: pageWidth, height: pageHeight)
    }

    private func turningPage(progress: Double) -> some View {
        let backSide = progress > 0.5
        return page(lines: backSide ? leftLines : rightLines, leading: backSide)
            .overlay(CurvedPage(leading: backSide).fill(Color.black.opacity(sin(progress * .pi) * 0.12)))
            .scaleEffect(x: backSide ? -1 : 1)
            .rotation3DEffect(
                .degrees(-180 * progress),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.45
            )
    }

    private func flipProgress(_ time: TimeInterval?) -> Double? {
        guard let time else { return nil }
        let local = time.truncatingRemainder(dividingBy: Self.period)
        guard local < Self.flipDuration else { return nil }
        let t = local / Self.flipDuration
        return t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
    }
}

private struct CurvedPage: Shape {
    let leading: Bool

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        if leading {
            p.move(to: CGPoint(x: w, y: 10))
            p.addQuadCurve(to: CGPoint(x: 0, y: 2), control: CGPoint(x: w * 0.45, y: -6))
            p.addLine(to: CGPoint(x: 0, y: h - 6))
            p.addQuadCurve(to: CGPoint(x: w, y: h), control: CGPoint(x: w * 0.45, y: h - 16))
        } else {
            p.move(to: CGPoint(x: 0, y: 10))
            p.addQuadCurve(to: CGPoint(x: w, y: 2), control: CGPoint(x: w * 0.55, y: -6))
            p.addLine(to: CGPoint(x: w, y: h - 6))
            p.addQuadCurve(to: CGPoint(x: 0, y: h), control: CGPoint(x: w * 0.55, y: h - 16))
        }
        p.closeSubpath()
        return p
    }
}

private struct StoryShimmer: ViewModifier {
    let active: Bool
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                if active {
                    GeometryReader { geo in
                        let band = max(geo.size.width * 0.45, 60)
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.75), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: band)
                        .offset(x: -band + phase * (geo.size.width + band * 2))
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                guard active else { return }
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}

private extension View {
    func storyShimmer(active: Bool) -> some View {
        modifier(StoryShimmer(active: active))
    }
}

#Preview {
    StoryWritingView(words: ["la mariposa", "la sandía", "la orilla", "la suerte"], line: "Writing a story…")
        .environmentObject(ThemeStore())
}
