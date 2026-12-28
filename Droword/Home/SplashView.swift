import SwiftUI

struct SplashView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var shown = false
    @State private var eyesOpen = false
    @State private var gaze: CGFloat = 0
    @State private var winking = false
    @State private var leaving = false

    private let quoteWidth: CGFloat = 58

    private var quoteHeight: CGFloat { quoteWidth * 346 / 221 }

    private var splashBg: Color {
        colorScheme == .dark ? .black : .white
    }

    private var inkColor: Color {
        colorScheme == .dark ? .white : Color(hex: "#16161D")
    }

    var body: some View {
        ZStack {
            splashBg.ignoresSafeArea()

            HStack(spacing: quoteWidth * 0.448) {
                quote(winks: false)
                quote(winks: true)
                    .rotationEffect(.degrees(winking ? -6 : 0), anchor: .bottom)
            }
            .scaleEffect(leaving ? 1.12 : (shown ? 1 : 0.6))
            .offset(y: shown ? 0 : 14)
            .opacity(leaving ? 0 : (shown ? 1 : 0))
        }
        .allowsHitTesting(false)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Droword"))
    }

    private func quote(winks: Bool) -> some View {
        QuoteGlyph()
            .fill(inkColor)
            .frame(width: quoteWidth, height: quoteHeight)
            .overlay(alignment: .topLeading) {
                eye(winks: winks)
            }
    }

    private func eye(winks: Bool) -> some View {
        let holeWidth = quoteWidth * 0.367
        let holeHeight = quoteHeight * 0.277
        let pupilWidth = quoteWidth * 0.28
        let pupilHeight = quoteWidth * 0.35
        let closed = winks && winking
        return ZStack(alignment: .top) {
            Ellipse()
                .fill(inkColor)
                .frame(width: pupilWidth, height: pupilHeight)
                .scaleEffect(x: eyesOpen ? 1 : 0.01, y: eyesOpen ? (closed ? 0.01 : 1) : 0.01)
                .offset(x: gaze * holeWidth * 0.14, y: holeHeight * 0.53 - pupilHeight / 2)
            UnevenRoundedRectangle(bottomTrailingRadius: holeHeight * 0.4)
                .fill(inkColor)
                .frame(width: holeWidth + 2, height: holeHeight * 0.8 + 1)
                .offset(x: -1, y: -1)
                .scaleEffect(x: 1, y: closed ? 1 : 0.001, anchor: .top)
        }
        .frame(width: holeWidth, height: holeHeight, alignment: .topLeading)
        .offset(x: quoteWidth * 0.633, y: quoteHeight * 0.263)
    }

    @MainActor
    private func play() async {
        if reduceMotion {
            eyesOpen = true
            withAnimation(.easeOut(duration: 0.2)) { shown = true }
            try? await Task.sleep(for: .milliseconds(700))
            onFinished()
            return
        }

        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.spring(response: 0.38, dampingFraction: 0.6)) { shown = true }
        try? await Task.sleep(for: .milliseconds(320))

        withAnimation(.spring(response: 0.22, dampingFraction: 0.55)) { eyesOpen = true }
        try? await Task.sleep(for: .milliseconds(260))

        withAnimation(.easeInOut(duration: 0.16)) { gaze = -1 }
        try? await Task.sleep(for: .milliseconds(200))
        withAnimation(.easeInOut(duration: 0.18)) { gaze = 0.6 }
        try? await Task.sleep(for: .milliseconds(200))

        Haptics.softTap()
        withAnimation(.easeIn(duration: 0.09)) { winking = true }
        try? await Task.sleep(for: .milliseconds(230))
        withAnimation(.spring(response: 0.24, dampingFraction: 0.5)) { winking = false }
        try? await Task.sleep(for: .milliseconds(300))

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
