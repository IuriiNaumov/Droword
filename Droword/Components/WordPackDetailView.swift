import SwiftUI

struct WordPackDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore

    let pack: WordPack

    @State private var addedWordIDs: Set<String> = []
    @State private var skippedWordIDs: Set<String> = []
    @State private var alreadyInDictionary: Set<String> = []
    @State private var addedCount = 0
    @ObservedObject private var packStore = WordPackStore.shared
    @ObservedObject private var network = NetworkMonitor.shared

    private var learning: String { languageStore.learningLanguage }
    private var native: String { languageStore.nativeLanguage }

    private var remote: [StarterWord]? {
        _ = packStore.revision
        return packStore.cached(pack: pack.id, learning: learning, native: native)
    }

    private var waitsForRemote: Bool {
        guard remote == nil, network.isConnected else { return false }
        return !packStore.hasFailed(pack: pack.id, learning: learning, native: native)
    }

    private var allWords: [StarterWord] {
        if let remote { return remote }
        if waitsForRemote { return [] }
        return WordPacksData.builtIn(packID: pack.id, learning: learning, native: native) ?? []
    }

    private var visibleWords: [StarterWord] {
        allWords.filter { word in
            let id = word.word
            return !addedWordIDs.contains(id) && !skippedWordIDs.contains(id) && !alreadyInDictionary.contains(id)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if visibleWords.isEmpty && addedCount > 0 {
                    WordsAddedPage(count: addedCount) {
                        dismiss()
                    }
                } else if waitsForRemote && visibleWords.isEmpty {
                    loadingView
                } else {
                    ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    Text(pack.titleKey)
                        .sheetTitle()

                    if !visibleWords.isEmpty {
                        HStack {
                            Text("\(visibleWords.count) words")
                                .font(themeStore.bold(20))
                                .foregroundStyle(themeStore.mainText)

                            Spacer()

                            if addedCount > 0 {
                                Text("\(addedCount) added")
                                    .font(themeStore.regular(13))
                                    .foregroundStyle(themeStore.accentBlue)
                            }
                        }

                        if visibleWords.count > 1 {
                            Button {
                                Haptics.lightImpact()
                                addAllWords()
                            } label: {
                                HStack(spacing: 6) {
                                    AddPlusIcon()
                                    Text("Add all")
                                }
                                .duo3DStyle(themeStore.mainAccentColor)
                            }
                            .buttonStyle(Duo3DButtonStyle())
                        }

                        ForEach(visibleWords, id: \.word) { word in
                            SelectableWordCard(
                                word: word.word,
                                translation: word.translation,
                                type: word.type,
                                transcription: word.transcription,
                                example: word.example,
                                explanation: word.explanation,
                                breakdown: word.breakdown,
                                collocations: word.collocations,
                                synonyms: word.synonyms,
                                antonyms: word.antonyms,
                                forms: word.forms,
                                tag: packTag,
                                onAdd: { addSingle(word) },
                                onSkip: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        _ = skippedWordIDs.insert(word.word)
                                    }
                                }
                            )
                            .transition(.scale.combined(with: .opacity))
                        }
                    }

                    if waitsForRemote {
                        loadingView
                    } else if allWords.isEmpty {
                        failedView
                    } else if visibleWords.isEmpty {
                        completionView
                    }
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.bottom, 20)
                .iPadContentWidth(600)
                    }
                }
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .solidTopEdge(themeStore.appBg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !(visibleWords.isEmpty && addedCount > 0) {
                        CloseButton()
                    }
                }
            }
        }
        .onAppear { Analytics.track("pack_open", ["pack": pack.id]) }
        .onAppear {
            detectAlreadyAdded()
        }
        .task(id: learning + native) {
            await packStore.load(pack: pack.id, learning: learning, native: native)
        }
        .onChange(of: packStore.revision) { _, _ in
            detectAlreadyAdded()
        }
    }

    private var loadingView: some View {
        PackDealingView(icon: pack.icon)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var failedView: some View {
        VStack(spacing: 12) {
            StickerSymbol(systemName: "wifi.slash", size: 72)
            Text("Couldn't load this pack. Check the connection and try again.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                Haptics.lightImpact()
                Task { await packStore.load(pack: pack.id, learning: learning, native: native) }
            } label: {
                Text("Try again")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .disabled(!network.isConnected)
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var completionView: some View {
        VStack(spacing: 12) {
            StickerSymbol(systemName: skippedWordIDs.isEmpty ? "checkmark.circle" : "rectangle.stack", size: 72)

            Text(skippedWordIDs.isEmpty ? "All words already in your dictionary" : "Skipped words stay in the pack for next time.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)

            Button {
                Haptics.lightImpact()
                dismiss()
            } label: {
                Text("Close")
                    .duo3DSecondaryStyle()
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var packTag: String? {
        WordPacksData.tagName(for: pack.id)
    }

    @discardableResult
    private func addWord(_ word: StarterWord) -> Bool {
        if let packTag {
            WordPacksData.ensureTag(packTag)
        }
        let newWord = word.asStoredWord(
            fromLanguage: learning,
            toLanguage: native,
            tag: packTag
        )
        store.add(newWord)
        addedWordIDs.insert(word.word)
        addedCount += 1
        return newWord.needsEnrichment
    }

    private func addSingle(_ word: StarterWord) {
        if addWord(word) {
            NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
        }
    }

    private func addAllWords() {
        var needsEnrichment = false
        for word in visibleWords where addWord(word) {
            needsEnrichment = true
        }
        if needsEnrichment {
            NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
        }
    }

    private func detectAlreadyAdded() {
        let existingWords = WordPackProgress.dictionaryKeys(store.words, language: learning)
        alreadyInDictionary = Set(allWords.filter { WordPackProgress.isSaved($0, in: existingWords) }.map(\.word))
    }
}

#Preview {
    WordPackDetailView(
        pack: WordPacksData.allPacks[0]
    )
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
    .environmentObject(WordsStore())
}
