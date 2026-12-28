import SwiftUI

struct StickerMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var delay: Double = 0
    var phase: Double = 0
    var amplitude: CGFloat = 1
    var tappable: Bool = true

    @State private var popped = false
    @State private var squash = false
    @State private var wiggle: Double = 0
    @State private var start = Date()

    func body(content: Content) -> some View {
        if reduceMotion || UITestSeed.isActive {
            content
        } else {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSince(start) + phase
                content
                    .offset(y: popped ? CGFloat(sin(t * 2 * .pi / 3.2)) * 4 * amplitude : 0)
                    .rotationEffect(.degrees(popped ? sin(t * 2 * .pi / 4.6) * 2.4 * Double(amplitude) : 0))
            }
            .rotationEffect(.degrees(wiggle))
            .scaleEffect(x: squash ? 1.08 : 1, y: squash ? 0.9 : 1, anchor: .bottom)
            .scaleEffect(popped ? 1 : 0.3)
            .rotationEffect(.degrees(popped ? 0 : -14))
            .opacity(popped ? 1 : 0)
            .contentShape(Rectangle())
            .onTapGesture {
                guard tappable else { return }
                Haptics.sparkleTick()
                wiggle = 12
                withAnimation(.spring(response: 0.32, dampingFraction: 0.22)) { wiggle = 0 }
            }
            .allowsHitTesting(tappable)
            .task {
                guard !popped else { return }
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.spring(response: 0.42, dampingFraction: 0.5)) { popped = true }
                try? await Task.sleep(for: .milliseconds(170))
                withAnimation(.easeOut(duration: 0.08)) { squash = true }
                try? await Task.sleep(for: .milliseconds(90))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { squash = false }
            }
        }
    }
}

struct StickerTwinkle: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var phase: Double = 0
    var delay: Double = 0.2

    @State private var popped = false
    @State private var start = Date()

    func body(content: Content) -> some View {
        if reduceMotion || UITestSeed.isActive {
            content
        } else {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSince(start) * 2 * .pi / 2.2 + phase
                content
                    .scaleEffect(1 + 0.12 * sin(t))
                    .rotationEffect(.degrees(8 * sin(t * 0.7)))
                    .opacity(0.82 + 0.18 * sin(t))
            }
            .scaleEffect(popped ? 1 : 0.1)
            .opacity(popped ? 1 : 0)
            .allowsHitTesting(false)
            .task {
                guard !popped else { return }
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.spring(response: 0.38, dampingFraction: 0.45)) { popped = true }
            }
        }
    }
}

extension View {
    func stickerMotion(delay: Double = 0, phase: Double = 0, amplitude: CGFloat = 1, tappable: Bool = true) -> some View {
        modifier(StickerMotion(delay: delay, phase: phase, amplitude: amplitude, tappable: tappable))
    }

    func stickerTwinkle(phase: Double = 0, delay: Double = 0.2) -> some View {
        modifier(StickerTwinkle(phase: phase, delay: delay))
    }
}

#Preview {
    HStack(spacing: 30) {
        StickerBulb(size: 120)
            .stickerMotion()
        StickerStar(tone: .gold, size: 40)
            .stickerTwinkle(phase: 1)
    }
    .padding()
    .environmentObject(ThemeStore())
}
