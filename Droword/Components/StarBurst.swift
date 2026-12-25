import SwiftUI

struct StarBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var trigger: Int
    var radius: CGFloat = 90
    var starSize: CGFloat = 22
    var ringColor: Color? = nil
    var tones: [StickerTone] = [.gold, .pink, .blue, .green, .purple, .gold, .pink, .blue]

    @State private var phase = 0

    var body: some View {
        ZStack {
            if let ringColor {
                Circle()
                    .stroke(ringColor, lineWidth: phase == 1 ? 3 : 8)
                    .frame(width: radius * 1.6, height: radius * 1.6)
                    .scaleEffect(phase == 0 ? 0.2 : (phase == 1 ? 0.9 : 1.25))
                    .opacity(phase == 1 ? 0.45 : 0)
            }

            ForEach(Array(tones.enumerated()), id: \.offset) { index, tone in
                let angle = Double(index) / Double(tones.count) * 2 * .pi - .pi / 2 + (index.isMultiple(of: 2) ? 0.14 : -0.1)
                let reach = radius * (index.isMultiple(of: 2) ? 1 : 0.8)
                let distance = phase == 0 ? 0 : (phase == 1 ? reach : reach * 1.18)
                StickerStar(tone: tone, size: index.isMultiple(of: 3) ? starSize * 1.35 : starSize)
                    .rotationEffect(.degrees(phase == 0 ? 0 : (index.isMultiple(of: 2) ? 40 : -35)))
                    .scaleEffect(phase == 0 ? 0.1 : (phase == 1 ? 1 : 0.4))
                    .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                    .opacity(phase == 1 ? 1 : 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in fire() }
    }

    private func fire() {
        guard !reduceMotion else { return }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { phase = 0 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(16))
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { phase = 1 }
            try? await Task.sleep(for: .milliseconds(480))
            withAnimation(.easeOut(duration: 0.45)) { phase = 2 }
        }
    }
}

#Preview {
    struct Demo: View {
        @State private var trigger = 0
        var body: some View {
            ZStack {
                StarBurst(trigger: trigger, ringColor: .purple)
                Button("Burst") { trigger += 1 }
            }
            .frame(width: 300, height: 300)
        }
    }
    return Demo()
}
