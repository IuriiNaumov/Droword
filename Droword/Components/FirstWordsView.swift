import SwiftUI

struct FirstWordsView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore

    let onDone: () -> Void
    let onScan: () -> Void
    let onAddOwn: () -> Void

    @State private var iconScale: CGFloat = 0.4
    @State private var textOpacity: Double = 0
    @State private var wordsOpacity: Double = 0
    @State private var buttonOpacity: Double = 0

    @ObservedObject private var packStore = WordPackStore.shared

    private var starterWords: [StarterWord] {
        if let bank = StarterWordBank.words(learning: languageStore.learningLanguage, native: languageStore.nativeLanguage) {
            return bank
        }
        _ = packStore.revision
        let basics = packStore.cached(pack: "basics", learning: languageStore.learningLanguage, native: languageStore.nativeLanguage) ?? []
        return Array(basics.prefix(5))
    }

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 196) {
                VStack(spacing: 0) {
                    StickerIcon(art: starterWords.isEmpty ? .scan : .letters, size: 88)
                        .scaleEffect(iconScale)

                    VStack(spacing: 8) {
                        Text(starterWords.isEmpty ? "Scan a page" : "Start with these words")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text(starterWords.isEmpty
                             ? "A photo becomes cards in your dictionary."
                             : "Add them now, or snap a page and keep what you see.")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 18)
                    .opacity(textOpacity)

                    if !starterWords.isEmpty {
                        VStack(spacing: 10) {
                            ForEach(Array(starterWords.enumerated()), id: \.offset) { _, starter in
                                wordRow(starter)
                            }
                        }
                        .padding(.top, 28)
                        .opacity(wordsOpacity)
                    }
                }
            } footer: {
                VStack(spacing: 12) {
                    if !starterWords.isEmpty {
                        Button {
                            addStarters()
                        } label: {
                            Text("Add these words")
                                .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    }

                    Button {
                        Haptics.lightImpact()
                        onScan()
                    } label: {
                        if starterWords.isEmpty {
                            Text("Scan a page")
                                .duo3DStyle(themeStore.mainAccentColor)
                        } else {
                            Text("Scan a page")
                                .duo3DSecondaryStyle()
                        }
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    Button {
                        Haptics.lightImpact()
                        onAddOwn()
                    } label: {
                        Text("My own word")
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 12)
                .opacity(buttonOpacity)
            }
        }
        .task(id: languageStore.learningLanguage + languageStore.nativeLanguage) {
            guard StarterWordBank.words(learning: languageStore.learningLanguage, native: languageStore.nativeLanguage) == nil else { return }
            await packStore.load(pack: "basics", learning: languageStore.learningLanguage, native: languageStore.nativeLanguage)
        }
        .onAppear {
            Haptics.mediumImpact()
            withAnimation(.spring(response: 0.46, dampingFraction: 0.72)) {
                iconScale = 1
            }
            withAnimation(.easeOut(duration: 0.35).delay(0.12)) {
                textOpacity = 1
            }
            withAnimation(.easeOut(duration: 0.35).delay(0.22)) {
                wordsOpacity = 1
            }
            withAnimation(.easeOut(duration: 0.3).delay(0.32)) {
                buttonOpacity = 1
            }
        }
    }

    private func addStarters() {
        Haptics.success()
        for starter in starterWords {
            store.add(
                starter.asStoredWord(
                    fromLanguage: languageStore.learningLanguage,
                    toLanguage: languageStore.nativeLanguage,
                    lockForms: true
                )
            )
        }
        onDone()
    }

    private func wordRow(_ starter: StarterWord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(starter.word)
                    .font(themeStore.bold(17))
                    .foregroundStyle(themeStore.mainText)

                if let transcription = starter.transcription {
                    Text("[\(transcription)]")
                        .font(themeStore.regular(12))
                        .foregroundStyle(themeStore.secondaryText)
                        .lineLimit(1)
                }
            }

            Text(starter.translation)
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.cardBg)
        )
    }
}

#Preview {
    FirstWordsView(onDone: {}, onScan: {}, onAddOwn: {})
        .environmentObject(ThemeStore())
        .environmentObject(LanguageStore())
        .environmentObject(WordsStore())
}
