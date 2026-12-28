import SwiftUI

extension ThemeStore.Palette {
    var matchingIcon: AppIconStyle? {
        switch self {
        case .duolingo: return .owl
        case .pixel: return .pixel
        case .glass: return .glass
        case .colorful, .custom: return nil
        }
    }
}

struct MatchIconPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let icon: AppIconStyle
    var onClose: () -> Void = {}

    @State private var current = AppIconChanger.currentStyle
    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var footerOpacity: Double = 0

    var body: some View {
        ZStack {
            SoftCoverWash(color: themeStore.mainAccentColor)

            SoftCoverCentered {
                VStack(spacing: 0) {
                    HStack(spacing: 18) {
                        AppIconArtwork(style: current, size: 64)
                            .opacity(0.55)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(themeStore.secondaryText)
                        AppIconArtwork(style: icon, size: 112)
                            .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
                    }
                    .scaleEffect(iconScale)
                    .accessibilityHidden(true)

                    VStack(spacing: 8) {
                        Text("Match the icon too?")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("The \(icon.title) icon goes with this theme. Put it on your home screen?")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 28)
                    .opacity(textOpacity)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.success()
                        AppIconChanger.apply(icon) { _ in }
                        close()
                    } label: {
                        Text("Change icon")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .accessibilityIdentifier("matchIcon.change")

                    Button {
                        Haptics.softTap()
                        close()
                    } label: {
                        Text("Keep my icon")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear(perform: play)
    }

    private func close() {
        dismiss()
        onClose()
    }

    private func play() {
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
        withAnimation(.easeOut(duration: 0.3).delay(0.35)) {
            footerOpacity = 1
        }
    }
}

#Preview {
    MatchIconPage(icon: .owl)
        .environmentObject(ThemeStore())
}
