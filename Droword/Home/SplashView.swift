import SwiftUI

struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var leaving = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            Image("LaunchWordmark")
                .scaleEffect(leaving && !reduceMotion ? 1.12 : 1)
        }
        .ignoresSafeArea()
        .opacity(leaving ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Droword"))
        .task {
            withAnimation(.easeOut(duration: 0.3)) { leaving = true }
            try? await Task.sleep(for: .milliseconds(300))
            onFinished()
        }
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
