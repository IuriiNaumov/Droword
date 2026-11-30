import SwiftUI

struct ReviewPromptPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let wordCount: Int
    let onRate: () -> Void
    let onLater: () -> Void

    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var starsVisible = false
    @State private var footerOpacity: Double = 0

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    SoftCoverHero(
                        systemName: "star.fill",
                        color: themeStore.iconAccent,
                        iconScale: iconScale
                    )

                    VStack(spacing: 8) {
                        Text("Enjoying Droword?")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text("You've saved \(wordCount) words. A quick rating helps other learners find Droword.")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 18)
                    .opacity(textOpacity)

                    HStack(spacing: 10) {
                        ForEach(0..<5, id: \.self) { index in
                            StickerStar(tone: .gold, size: 36)
                                .scaleEffect(starsVisible ? 1 : 0.4)
                                .opacity(starsVisible ? 1 : 0)
                                .animation(
                                    .spring(response: 0.4, dampingFraction: 0.6)
                                        .delay(reduceMotion ? 0 : 0.25 + Double(index) * 0.07),
                                    value: starsVisible
                                )
                        }
                    }
                    .padding(.top, 28)
                    .accessibilityHidden(true)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.success()
                        onRate()
                    } label: {
                        Text("Rate Droword")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    Button {
                        Haptics.softTap()
                        onLater()
                    } label: {
                        Text("Not now")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear(perform: play)
    }

    private func play() {
        Haptics.encourage()
        guard !reduceMotion else {
            iconScale = 1
            textOpacity = 1
            starsVisible = true
            footerOpacity = 1
            return
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
            iconScale = 1
        }
        withAnimation(.easeOut(duration: 0.35).delay(0.12)) {
            textOpacity = 1
        }
        Task { @MainActor in
            starsVisible = true
            try? await Task.sleep(for: .seconds(0.5))
            withAnimation(.easeOut(duration: 0.3)) {
                footerOpacity = 1
            }
        }
    }
}

#Preview {
    ReviewPromptPage(wordCount: 10, onRate: {}, onLater: {})
        .environmentObject(ThemeStore())
}
