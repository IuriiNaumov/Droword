import SwiftUI

struct SplashView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var shown = false
    @State private var open = false
    @State private var wordIndex: Int?
    @State private var snap = false
    @State private var burst = 0
    @State private var wordmark = false
    @State private var leaving = false

    static let words = ["hola", "bonjour", "привет", "hello"]

    private let quoteWidth: CGFloat = 58

    private var quoteHeight: CGFloat { quoteWidth * 346 / 221 }

    private var splashBg: Color {
        colorScheme == .dark ? .black : .white
    }

    private var inkColor: Color {
        colorScheme == .dark ? .white : Color(hex: "#16161D")
    }

    private var gap: CGFloat {
        open ? 176 : quoteWidth * 0.448
    }

    var body: some View {
        ZStack {
            splashBg.ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    StarBurst(trigger: burst, radius: 110, starSize: 20, ringColor: Color("AccentBlue"))
                    HStack(spacing: 0) {
                        quote
                            .rotationEffect(.degrees(open ? -8 : 0), anchor: .bottomTrailing)
                        ZStack {
                            if let wordIndex {
                                Text(verbatim: Self.words[wordIndex])
                                    .font(.custom("Onest-ExtraBold", size: 34))
                                    .foregroundStyle(Color("AccentBlue"))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                                    .fixedSize()
                                    .id(wordIndex)
                                    .transition(.asymmetric(
                                        insertion: .scale(scale: 0.3).combined(with: .opacity).combined(with: .offset(y: 10)),
                                        removal: .scale(scale: 1.2).combined(with: .opacity).combined(with: .offset(y: -10))
                                    ))
                            }
                        }
                        .frame(width: gap)
                        quote
                            .rotationEffect(.degrees(open ? 8 : 0), anchor: .bottomLeading)
                    }
                    .scaleEffect(snap ? 1.12 : 1)
                }

                Text(verbatim: "droword")
                    .font(.custom("Onest-ExtraBold", size: 30))
                    .tracking(-0.4)
                    .foregroundStyle(inkColor)
                    .opacity(wordmark ? 1 : 0)
                    .offset(y: wordmark ? 0 : 12)
                    .scaleEffect(wordmark ? 1 : 0.8)
            }
            .scaleEffect(leaving ? 1.1 : (shown ? 1 : 0.6))
            .opacity(leaving ? 0 : (shown ? 1 : 0))
        }
        .allowsHitTesting(false)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Droword"))
    }

    private var quote: some View {
        QuoteGlyph()
            .fill(inkColor)
            .frame(width: quoteWidth, height: quoteHeight)
    }

    @MainActor
    private func play() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.25)) {
                shown = true
                wordmark = true
            }
            try? await Task.sleep(for: .milliseconds(800))
            onFinished()
            return
        }

        try? await Task.sleep(for: .milliseconds(100))
        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
            shown = true
            open = true
        }
        try? await Task.sleep(for: .milliseconds(260))

        for index in Self.words.indices {
            Haptics.sparkleTick()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.6)) { wordIndex = index }
            try? await Task.sleep(for: .milliseconds(240))
        }

        withAnimation(.easeIn(duration: 0.12)) { wordIndex = nil }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.58)) { open = false }
        try? await Task.sleep(for: .milliseconds(170))

        Haptics.softTap()
        burst += 1
        withAnimation(.spring(response: 0.2, dampingFraction: 0.45)) { snap = true }
        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.spring(response: 0.34, dampingFraction: 0.55)) {
            snap = false
            wordmark = true
        }
        try? await Task.sleep(for: .milliseconds(620))

        withAnimation(.easeIn(duration: 0.2)) { leaving = true }
        try? await Task.sleep(for: .milliseconds(160))
        onFinished()
    }
}

struct QuoteGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.35))
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.6, y: rect.minY),
            control1: CGPoint(x: rect.minX, y: rect.minY + h * 0.1),
            control2: CGPoint(x: rect.minX + w * 0.22, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + h * 0.263))
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.633, y: rect.minY + h * 0.4),
            control1: CGPoint(x: rect.minX + w * 0.74, y: rect.minY + h * 0.263),
            control2: CGPoint(x: rect.minX + w * 0.633, y: rect.minY + h * 0.31)
        )
        path.addLine(to: CGPoint(x: rect.minX + w * 0.633, y: rect.minY + h * 0.54))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + h * 0.54))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview("Light") {
    SplashView(onFinished: {})
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    SplashView(onFinished: {})
        .preferredColorScheme(.dark)
}
