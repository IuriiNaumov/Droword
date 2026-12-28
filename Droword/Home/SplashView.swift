import SwiftUI

struct SplashView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var wordIndex: Int?
    @State private var leaving = false

    static let words = ["hola", "bonjour", "привет", "hello", "droword"]

    private var splashBg: Color {
        colorScheme == .dark ? .black : .white
    }

    private var inkColor: Color {
        colorScheme == .dark ? .white : Color(hex: "#16161D")
    }

    private var isLast: Bool { wordIndex == Self.words.count - 1 }

    var body: some View {
        ZStack {
            splashBg.ignoresSafeArea()

            ZStack {
                if let wordIndex {
                    Text(verbatim: Self.words[wordIndex])
                        .font(.custom("Onest-ExtraBold", size: isLast ? 44 : 38))
                        .tracking(-0.6)
                        .foregroundStyle(isLast ? inkColor : Color("AccentBlue"))
                        .lineLimit(1)
                        .fixedSize()
                        .id(wordIndex)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.3).combined(with: .opacity).combined(with: .offset(y: 12)),
                            removal: .scale(scale: 1.2).combined(with: .opacity).combined(with: .offset(y: -12))
                        ))
                }
            }
            .scaleEffect(leaving ? 1.1 : 1)
            .opacity(leaving ? 0 : 1)
        }
        .allowsHitTesting(false)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Droword"))
    }

    @MainActor
    private func play() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.25)) { wordIndex = Self.words.count - 1 }
            try? await Task.sleep(for: .milliseconds(800))
            onFinished()
            return
        }

        try? await Task.sleep(for: .milliseconds(120))
        for index in Self.words.indices {
            let last = index == Self.words.count - 1
            if last { Haptics.softTap() } else { Haptics.sparkleTick() }
            withAnimation(.spring(response: last ? 0.34 : 0.26, dampingFraction: last ? 0.55 : 0.6)) {
                wordIndex = index
            }
            try? await Task.sleep(for: .milliseconds(last ? 750 : 260))
        }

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
