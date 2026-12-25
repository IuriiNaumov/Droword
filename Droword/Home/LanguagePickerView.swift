import SwiftUI

struct LanguageSelectionView: View {
    @EnvironmentObject var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var store: WordsStore

    private enum PendingChange: Equatable {
        case learning(String)
        case swap(native: String, learning: String)
    }

    @State private var pending: PendingChange?
    @State private var interfaceOffer: String?

    private var nativeBinding: Binding<String> {
        Binding(
            get: { languageStore.nativeLanguage },
            set: { newValue in
                guard newValue != languageStore.nativeLanguage else { return }
                languageStore.nativeLanguage = newValue
                offerInterface(for: newValue)
            }
        )
    }

    private var learningBinding: Binding<String> {
        Binding(
            get: { languageStore.learningLanguage },
            set: { newValue in
                guard newValue != languageStore.learningLanguage else { return }
                if store.words.isEmpty {
                    languageStore.learningLanguage = newValue
                } else {
                    pending = .learning(newValue)
                }
            }
        )
    }

    private var pendingAlertTitle: String {
        switch pending {
        case .learning(let name):
            return String(localized: "Switch to \(name)?")
        case .swap(_, let learning):
            return String(localized: "Switch to \(learning)?")
        case .none:
            return ""
        }
    }

    private var pendingAlertMessage: LocalizedStringKey {
        "You have \(store.words.count) words in \(languageStore.learningLanguage). They will stay in your dictionary."
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                Text("Language Pair")
                    .sheetTitle()

                LanguagePairHero(
                    nativeName: languageStore.nativeLanguage,
                    learningName: languageStore.learningLanguage,
                    onSwap: swapLanguages
                )

                Text(LanguageLevels.localizedLabel(forCode: languageStore.learningLevel))
                    .font(themeStore.bold(13))
                    .foregroundStyle(themeStore.mainText)
                    .padding(.vertical, 5)
                    .padding(.horizontal, 14)
                    .background(Capsule().fill(selectedLanguageColor.opacity(0.14)))

                LanguageCubePicker(
                    selectedLanguage: nativeBinding,
                    title: "I speak",
                    languages: LanguageCatalog.availableLanguages,
                    blockedLanguage: languageStore.learningLanguage,
                    identifier: "native"
                )

                LanguageCubePicker(
                    selectedLanguage: learningBinding,
                    title: "I'm learning",
                    languages: LanguageCatalog.availableLanguages,
                    blockedLanguage: languageStore.nativeLanguage
                )

                LanguageLevelPicker(color: selectedLanguageColor)
            }
            .padding(.horizontal, DesignSpacing.screenInset)
            .padding(.bottom, 50)
        }
        .background(themeStore.appBg.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                SettingsBackButton()
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .fullScreenCover(isPresented: languageAlertPresented) {
            CustomAlertView(
                icon: "arrow.left.arrow.right",
                iconColor: themeStore.accentPurple,
                title: LocalizedStringKey(pendingAlertTitle),
                message: pendingAlertMessage,
                primaryButton: .init(title: "Switch", style: .primary) {
                    applyPending()
                },
                secondaryButton: .init(title: "Cancel", style: .cancel) {
                    pending = nil
                }
            )
            .environmentObject(themeStore)
        }
        .fullScreenCover(isPresented: interfaceOfferPresented) {
            if let native = interfaceOffer {
                CustomAlertView(
                    icon: "globe",
                    iconColor: themeStore.accentPurple,
                    title: "Switch the app to \(native) too?",
                    message: "Translations and hints already follow the language you speak. The app menus can stay as they are.",
                    primaryButton: .init(title: "Switch the app", style: .primary) {
                        interfaceOffer = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            AppLanguage.follow(native: native)
                        }
                    },
                    secondaryButton: .init(title: "Only the language I speak", style: .cancel) {
                        interfaceOffer = nil
                    }
                )
                .environmentObject(themeStore)
            }
        }
    }

    private var interfaceOfferPresented: Binding<Bool> {
        Binding(
            get: { interfaceOffer != nil },
            set: { isPresented in
                if !isPresented { interfaceOffer = nil }
            }
        )
    }

    private func offerInterface(for native: String) {
        guard AppLanguage.offersSwitch(toNative: native) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            interfaceOffer = native
        }
    }

    private var languageAlertPresented: Binding<Bool> {
        Binding(
            get: { pending != nil },
            set: { isPresented in
                if !isPresented { pending = nil }
            }
        )
    }

    private var selectedLanguageColor: Color { themeStore.mainAccentColor }

    private func swapLanguages() {
        let newNative = languageStore.learningLanguage
        let newLearning = languageStore.nativeLanguage
        guard newNative != newLearning else { return }

        if store.words.isEmpty {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                languageStore.nativeLanguage = newNative
                languageStore.learningLanguage = newLearning
            }
            offerInterface(for: newNative)
        } else {
            pending = .swap(native: newNative, learning: newLearning)
        }
    }

    private func applyPending() {
        switch pending {
        case .learning(let name):
            languageStore.learningLanguage = name
        case .swap(let native, let learning):
            languageStore.nativeLanguage = native
            languageStore.learningLanguage = learning
            pending = nil
            offerInterface(for: native)
            return
        case .none:
            break
        }
        pending = nil
    }
}

#Preview {
    LanguageSelectionView()
        .environmentObject({
            let store = LanguageStore()
            store.nativeLanguage = "Русский"
            store.learningLanguage = "日本語"
            return store
        }())
        .environmentObject(ThemeStore())
        .environmentObject(WordsStore())
}
