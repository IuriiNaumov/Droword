import SwiftUI

struct ProSparkleField: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var count: Int = 44
    var moving: Bool = true

    @State private var started: Date?

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let origin = started ?? context.date
            let t = (moving && !reduceMotion) ? context.date.timeIntervalSince(origin) : 0
            Canvas { canvas, size in
                guard size.width > 0, size.height > 0, let star = canvas.resolveSymbol(id: 0) else { return }
                for index in 0..<count {
                    let seed = Double(index)
                    let x = MotionCurve.noise(seed * 12.9898) * size.width
                    let speed = 4 + MotionCurve.noise(seed * 4.1414) * 8
                    let rise = (MotionCurve.noise(seed * 78.233) * size.height - t * speed)
                        .truncatingRemainder(dividingBy: size.height)
                    let y = rise < 0 ? rise + size.height : rise
                    let scale = 0.35 + MotionCurve.noise(seed * 3.7) * 0.75
                    let twinkle = 0.5 + 0.5 * sin(t * (0.8 + MotionCurve.noise(seed * 9.1) * 1.6) + seed)
                    canvas.opacity = 0.25 + 0.65 * twinkle
                    var layer = canvas
                    layer.translateBy(x: x, y: y)
                    layer.scaleBy(x: scale, y: scale)
                    layer.draw(star, at: .zero)
                }
            } symbols: {
                Image(systemName: "sparkle")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .tag(0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            if moving { started = Date() }
        }
        .onChange(of: moving) { _, isMoving in
            if isMoving, started == nil { started = Date() }
        }
    }
}

#Preview {
    ProSparkleField()
        .background(LinearGradient(colors: [.blue, .purple, .pink], startPoint: .bottomLeading, endPoint: .topTrailing))
}
