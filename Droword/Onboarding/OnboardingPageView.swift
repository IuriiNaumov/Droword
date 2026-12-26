import SwiftUI

struct OnboardingPageModel: Identifiable, Equatable {
    let id = UUID()
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let illustrationStyle: IllustrationStyle
    let accent: Color

    enum IllustrationStyle: Equatable {
        case dictionary
        case practice
        case customize
    }
}

struct OnboardingPageView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let model: OnboardingPageModel
    let animateStage: Bool
    let dragOffset: CGSize
    let containerSize: CGSize

    @State private var showArt = false

    var body: some View {
        VStack {
            Spacer(minLength: 0)

            VStack(spacing: 22) {
                illustration
                    .opacity(showArt ? 1 : 0)
                    .animation(.easeOut(duration: 0.35), value: showArt)

                VStack(spacing: 10) {
                    Text(model.title)
                        .font(themeStore.display(32))
                        .foregroundStyle(themeStore.mainText)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(model.subtitle)
                        .font(themeStore.regular(16))
                        .foregroundStyle(themeStore.mainText.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .lineLimit(6)
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 168, alignment: .top)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: animateStage) { _, newValue in
            if newValue { stagedReveal() }
        }
        .onAppear { stagedReveal() }
    }

    private var illustration: some View {
        let size = min(containerSize.width * 0.65, containerSize.height * 0.4, 300)
        let px = dragOffset.width * 0.25
        let py = dragOffset.height * 0.18

        return ZStack {
            switch model.illustrationStyle {
            case .dictionary:
                DictionaryIllustration(accent: model.accent, size: size, px: px, py: py)
            case .practice:
                PracticeIllustration(accent: model.accent, size: size, px: px, py: py)
            case .customize:
                CustomizeIllustration(accent: model.accent, size: size, px: px, py: py)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func stagedReveal() {
        showArt = false
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.35)) {
                showArt = true
            }
        }
    }
}

#Preview {
    OnboardingPageView(
        model: OnboardingPageModel(
            title: "Build your dictionary",
            subtitle: "Save words with examples and tags.",
            illustrationStyle: .dictionary,
            accent: .blue
        ),
        animateStage: true,
        dragOffset: .zero,
        containerSize: CGSize(width: 390, height: 844)
    )
    .environmentObject(ThemeStore())
}
