import SwiftUI

enum DailyLimitKind: String, Identifiable {
    case voice
    case aiCards
    case scans
    case stories

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .voice: "speaker.wave.2"
        case .aiCards: "wand.and.stars"
        case .scans: "doc.text.viewfinder"
        case .stories: "book"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .voice: "That's all the voice for today"
        case .aiCards: "That's all the AI cards for today"
        case .scans: "That's all the scans for today"
        case .stories: "That's all the stories for today"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .voice: "Words you already heard today still play. New ones come back tomorrow, or right now with PRO."
        case .aiCards: "I saved your word anyway. I'll fill in the card tomorrow, or right now with PRO."
        case .scans: "Free scans come back tomorrow. With PRO, scan as many pages as you like."
        case .stories: "Free stories come back tomorrow. With PRO, read as many as you like."
        }
    }
}

struct LimitReachedPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false

    let kind: DailyLimitKind

    @State private var showPremiumWall = false
    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var footerOpacity: Double = 0

    var body: some View {
        ZStack {
            SoftCoverWash(color: themeStore.mainAccentColor)

            SoftCoverCentered {
                VStack(spacing: 0) {
                    SoftCoverHero(
                        systemName: kind.icon,
                        color: themeStore.iconAccent,
                        iconScale: iconScale
                    )

                    VStack(spacing: 8) {
                        Text(kind.title)
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(kind.subtitle)
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 18)
                    .opacity(textOpacity)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.success()
                        showPremiumWall = true
                    } label: {
                        Text("Get PRO")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    Button {
                        Haptics.softTap()
                        dismiss()
                    } label: {
                        Text("Tomorrow then")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear(perform: play)
        .fullScreenCover(isPresented: $showPremiumWall, onDismiss: {
            if isPremium { dismiss() }
        }) {
            PremiumView(asWall: true)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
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
        withAnimation(.easeOut(duration: 0.3).delay(0.35)) {
            footerOpacity = 1
        }
    }
}

extension View {
    func dailyLimitCover(_ kind: Binding<DailyLimitKind?>, onClose: (() -> Void)? = nil) -> some View {
        modifier(DailyLimitCoverModifier(kind: kind, onClose: onClose))
    }
}

private struct DailyLimitCoverModifier: ViewModifier {
    @EnvironmentObject private var themeStore: ThemeStore
    @Binding var kind: DailyLimitKind?
    let onClose: (() -> Void)?

    func body(content: Content) -> some View {
        content.fullScreenCover(item: $kind, onDismiss: onClose) { kind in
            LimitReachedPage(kind: kind)
                .environmentObject(themeStore)
        }
    }
}

#Preview {
    LimitReachedPage(kind: .voice)
        .environmentObject(ThemeStore())
}
