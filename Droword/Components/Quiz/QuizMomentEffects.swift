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
