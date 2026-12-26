import SwiftUI

struct SharedWordPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let payload: SharedWordPayload

    @State private var added = false
    @State private var burst = 0
    @State private var appeared = false

    private var sameLearning: Bool { payload.f == languageStore.learningLanguage }
    private var sameNative: Bool { payload.n == languageStore.nativeLanguage }

    private var alreadySaved: Bool {
        let key = payload.w.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.words.contains {
            $0.fromLanguage == payload.f && $0.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
        }
    }

    private var showsTranslation: Bool { sameNative || !sameLearning }

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        Text("A word for you")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text(subtitle)
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        LanguageFlagView(language: payload.f, width: 24, height: 17)
                        Text(verbatim: payload.f)
                            .font(themeStore.medium(14))
                            .foregroundStyle(themeStore.secondaryText)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 28)
                    .padding(.bottom, 8)

                    WordCardFace(
                        word: payload.w,
                        translation: showsTranslation ? payload.t : nil,
                        type: payload.y,
                        example: payload.e.map {
                            WordCardFace<EmptyView>.highlightedExample($0, word: payload.w, forms: payload.fm ?? [], themeStore: themeStore)
                        },
                        transcription: payload.p,
                        explanation: showsTranslation ? payload.x : nil
                    ) {
                        EmptyView()
                    }
                    .overlay {
                        StarBurst(trigger: burst)
                            .allowsHitTesting(false)
                    }
                    .scaleEffect(appeared ? 1 : 0.94)
                    .opacity(appeared ? 1 : 0)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    if alreadySaved && !added {
                        Button {
                            Haptics.softTap()
                            dismiss()
                        } label: {
                            Text("Close")
                                .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    } else {
                        Button(action: add) {
                            HStack(spacing: 8) {
                                if added {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 15, weight: .bold))
                                    Text("Added")
                                } else {
                                    AddPlusIcon()
                                    Text("Add to my dictionary")
                                }
                            }
                            .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                        .disabled(added)

                        Button {
                            Haptics.softTap()
                            dismiss()
                        } label: {
                            Text("Not now")
                                .duo3DSecondaryStyle()
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    }
                }
            }
        }
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { appeared = true }
            }
        }
    }

    private var subtitle: String {
        if alreadySaved && !added {
            return String(localized: "This word is already in your dictionary.")
        }
        if !sameLearning {
            return String(localized: "This word is in \(payload.f). You're learning \(languageStore.learningLanguage) right now, but you can still keep it.")
        }
        if !sameNative {
            return String(localized: "A friend shared it from Droword. I'll translate it into \(languageStore.nativeLanguage) when you add it.")
        }
        return String(localized: "A friend shared it from Droword. Add it and it'll show up in your lessons.")
    }

    private func add() {
        var word = payload.storedWord()
        if sameLearning && !sameNative {
            word.translation = nil
            word.explanation = nil
            word.toLanguage = languageStore.nativeLanguage
            word.needsEnrichment = true
        } else if !sameLearning {
            word.needsEnrichment = false
        }
        store.add(word)
        if sameLearning {
            TTSPlayer.prefetch(word.word)
        }
        if word.needsEnrichment {
            NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
        }
        Haptics.quizMatch()
        Analytics.track("shared_word_added", ["sameLanguage": sameLearning ? "1" : "0"])
        added = true
        burst += 1
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.4 : 0.9))
            dismiss()
        }
    }
}

#Preview {
    SharedWordPage(payload: SharedWordPayload(word: StoredWord(
        word: "la orilla",
        type: "noun",
        translation: "берег",
        example: "Caminamos por la orilla del mar al atardecer.",
        transcription: "la oˈɾiʎa",
        fromLanguage: "Español",
        toLanguage: "Русский"
    )))
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
    .environmentObject(WordsStore())
}
