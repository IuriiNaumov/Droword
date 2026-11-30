import SwiftUI

struct ProFeatureIconCluster: View {
    var t: Double = 0
    var still: Bool = false

    private let icons: [(style: AppIconStyle, x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (.classic, 0, -96, 86),
        (.owl, -86, 4, 72),
        (.pixel, 86, 4, 72),
        (.crystal, -40, 104, 60),
        (.wordLime, 40, 104, 60)
    ]

    var body: some View {
        ZStack {
            ForEach(Array(icons.enumerated()), id: \.offset) { index, icon in
                let delay = 0.1 + 0.12 * Double(index)
                let appear = still ? 1 : MotionCurve.easeOutBack(MotionCurve.ramp(t, from: delay, duration: 0.5))
                let bob = still ? 0 : sin(t * 1.6 + Double(index) * 1.3) * 5
                AppIconArtwork(style: icon.style, size: icon.size)
                    .padding(icon.size * 0.07)
                    .background(
                        RoundedRectangle(cornerRadius: icon.size * 0.28, style: .continuous)
                            .fill(Color.white)
                    )
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
                    .scaleEffect(0.7 + 0.3 * appear)
                    .offset(x: icon.x, y: icon.y + bob)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    ProFeatureIconCluster(t: 2)
        .frame(height: 380)
        .background(LinearGradient(colors: [.blue, .purple, .pink], startPoint: .bottomLeading, endPoint: .topTrailing))
}
