import SwiftUI

struct ReminderTimePage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let currentText: String
    let suggestedText: String
    let onMove: () -> Void
    let onKeep: () -> Void

    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var footerOpacity: Double = 0

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    SoftCoverHero(
                        systemName: "calendar",
                        color: themeStore.iconAccent,
                        iconScale: iconScale
                    )

                    VStack(spacing: 8) {
                        Text("Move your reminder?")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text("You usually study around \(suggestedText), but I nudge you at \(currentText). Want me to show up when you're actually free?")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 18)

                    HStack(spacing: 14) {
                        timeChip(currentText, highlighted: false)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(themeStore.mainText)
                            .accessibilityHidden(true)
                        timeChip(suggestedText, highlighted: true)
                    }
                    .padding(.top, 28)
                }
                .opacity(textOpacity)
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.success()
                        onMove()
                    } label: {
                        Text("Move to \(suggestedText)")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    Button {
                        Haptics.softTap()
                        onKeep()
                    } label: {
                        Text("Keep \(currentText)")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear(perform: play)
    }

    private func timeChip(_ text: String, highlighted: Bool) -> some View {
        Text(verbatim: text)
            .font(themeStore.bold(22))
            .foregroundStyle(highlighted ? themeStore.mainAccentColor : themeStore.secondaryText)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(highlighted ? themeStore.mainAccentColor.opacity(0.14) : themeStore.cardBg)
            )
    }

    private func play() {
        Haptics.encourage()
        guard !reduceMotion else {
            iconScale = 1
            textOpacity = 1
            footerOpacity = 1
            return
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
            iconScale = 1
        }
        withAnimation(.easeOut(duration: 0.35).delay(0.12)) {
            textOpacity = 1
        }
        withAnimation(.easeOut(duration: 0.3).delay(0.45)) {
            footerOpacity = 1
        }
    }
}

#Preview {
    ReminderTimePage(currentText: "12:00", suggestedText: "21:00", onMove: {}, onKeep: {})
        .environmentObject(ThemeStore())
}
