import SwiftUI

struct OnboardingLanguagePage: View {
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore

    var body: some View {
        ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    OnboardingHeader(
                        title: "Pick your languages",
                        subtitle: "The one you speak and the one you want to learn."
                    )
                    .padding(.horizontal, 20)

                    LanguagePairHero(
                        nativeName: languageStore.nativeLanguage,
                        learningName: languageStore.learningLanguage,
                        onSwap: {
                            let native = languageStore.nativeLanguage
                            let learning = languageStore.learningLanguage
                            guard native != learning else { return }
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                languageStore.nativeLanguage = learning
                                languageStore.learningLanguage = native
                            }
                        }
                    )
                    .padding(.top, 8)

                    LanguageCubePicker(
                        selectedLanguage: $languageStore.nativeLanguage,
                        title: "I speak",
                        languages: LanguageCatalog.availableLanguages,
                        blockedLanguage: languageStore.learningLanguage
                    )

                    LanguageCubePicker(
                        selectedLanguage: $languageStore.learningLanguage,
                        title: "I’m learning",
                        languages: LanguageCatalog.availableLanguages,
                        blockedLanguage: languageStore.nativeLanguage
                    )
                }
                .padding(.top, 54)
                .padding(.bottom, 12)
        }
        .onChange(of: languageStore.nativeLanguage) { _, native in
            AppLanguage.follow(native: native)
        }
    }
}

struct OnboardingLevelPage: View {
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore

    var body: some View {
        ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    OnboardingHeader(
                        title: "What's your level?",
                        subtitle: "I'll pick words and examples that fit. You can change this later."
                    )
                    .padding(.horizontal, 20)

                    LanguageLevelPicker(showTitle: false)
                }
                .padding(.top, 54)
                .padding(.bottom, 12)
        }
    }
}

struct OnboardingHeader: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(themeStore.display(32))
                .foregroundStyle(themeStore.mainText)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Light") {
    let store = LanguageStore()
    store.nativeLanguage = "English"
    store.learningLanguage = "Español"
    return OnboardingLanguagePage()
        .environmentObject(store)
        .environmentObject(ThemeStore())
}

#Preview("Level") {
    let store = LanguageStore()
    store.learningLanguage = "日本語"
    return OnboardingLevelPage()
        .environmentObject(store)
        .environmentObject(ThemeStore())
}
