import SwiftUI

struct AddWordView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore

    var initialWord: String = ""
    @ObservedObject var store: WordsStore
    @State private var word = ""
    @State private var translation = ""
    @State private var comment = ""
    @State private var selectedTag: String? = nil
    @State private var isAdding = false
    @State private var showOfflineAlert = false
    @State private var showOfflineToast = false
    @State private var showDuplicateAlert = false
    @State private var showErrorToast = false
    @State private var limitKind: DailyLimitKind?
    @State private var offeredLanguage: String?
    @State private var pendingTranslation: TranslationResult?
    @State private var showScanWords = false
    @ObservedObject private var network = NetworkMonitor.shared
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.hasSeenOfflineAlert) private var hasSeenOfflineAlert: Bool = false
    @FocusState private var focusedField: Field?
    @State private var didAppear = false

    @State private var wordPlaceholder = ""
    @State private var translationPlaceholder = ""
    @State private var commentPlaceholder = ""
    enum Field { case word, translation, comment }

    private let wordPlaceholders: [LocalizedStringResource] = [
        "Something you heard today?",
        "Add a word you liked",
        "New word to remember",
        "Your word of the day",
        "Learned something cool?"
    ]
    private let translationPlaceholders: [LocalizedStringResource] = [
        "Add translation if you know it",
        "Not sure? Skip for now",
        "Write the meaning here",
        "I can translate it for you"
    ]
    private let commentPlaceholders: [LocalizedStringResource] = [
        "Where did you hear it?",
        "What does it remind you of?",
        "A scene from a movie?",
        "Link it to something you know"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("New word")
                            .sheetTitle()

                        wordSection
                        translationSection
                        commentSection
                        Group {
                            if didAppear {
                                TagsView(selectedTag: $selectedTag, showManagementControls: false, wraps: true)
                                    .environmentObject(store)
                            } else {
                                Color.clear.frame(height: 1)
                            }
                        }
                    }
                    .padding(.horizontal, DesignSpacing.screenInset)
                    .padding(.bottom, 12)
                    .iPadContentWidth(600)
                }
                .scrollDismissesKeyboard(.interactively)

                Button {
                    Haptics.addWordTap()
                    Task { await addWord() }
                } label: {
                    ZStack {
                        addWordLabel
                            .foregroundStyle(.clear)

                        if isAdding {
                            BouncingDotsView()
                        } else {
                            addWordLabel
                                .foregroundStyle(themeStore.isGlass ? themeStore.mainText : .white)
                        }
                    }
                    .duo3DStyle(themeStore.mainAccentColor, isDisabled: word.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .buttonStyle(Duo3DButtonStyle())
                .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty || isAdding)
                .accessibilityLabel(Text(isAdding ? "Adding word" : "Add word"))
                .accessibilityHint(Text("Adds the word to your dictionary"))
                .accessibilityIdentifier("addword.submit")
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.bottom, 12)
                .iPadContentWidth(600)
            }
            .disabled(isAdding)
            .background(themeStore.appBg.ignoresSafeArea())
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        guard network.isConnected else { return }
                        showScanWords = true
                    } label: {
                        Image(systemName: "doc.text.viewfinder")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(
                                network.isConnected
                                    ? themeStore.mainText
                                    : themeStore.secondaryText.opacity(0.35)
                            )
                    }
                    .disabled(!network.isConnected)
                    .accessibilityLabel(Text("Scan words from photo"))
                    .accessibilityHint(
                        Text(network.isConnected
                             ? "Opens camera to scan a word list"
                             : "Needs an internet connection")
                    )
                }
            }
            .fullScreenCover(isPresented: $showScanWords) {
                ScanWordsView(store: store)
                    .environmentObject(themeStore)
                    .environmentObject(languageStore)
                    .environmentObject(store)
                    .tint(themeStore.mainAccentColor)
                    .transaction { $0.disablesAnimations = true }
            }
            .fullScreenCover(isPresented: $showOfflineAlert) {
                CustomAlertView(
                    icon: "wifi.slash",
                    iconColor: themeStore.accentGold,
                    title: "No internet connection",
                    message: "The word will be saved and enriched with translation and examples once you're back online.",
                    primaryButton: .init(title: "Add anyway", style: .primary) {
                        let trimmedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
                        addWordOffline(trimmedWord)
                        hasSeenOfflineAlert = true
                        showOfflineAlert = false
                    },
                    secondaryButton: .init(title: "Cancel", style: .cancel) {
                        showOfflineAlert = false
                    }
                )
                .environmentObject(themeStore)
            }
            .fullScreenCover(isPresented: languageOfferPresented) {
                if let offered = offeredLanguage {
                    CustomAlertView(
                        icon: "character.book.closed",
                        iconColor: themeStore.accentPurple,
                        title: "Switch to \(offered)?",
                        message: languageOfferMessage(offered),
                        primaryButton: .init(title: "Switch language", style: .primary) {
                            let language = offered
                            offeredLanguage = nil
                            Task { await confirmLanguageSwitch(to: language) }
                        },
                        secondaryButton: .init(title: "Keep \(languageStore.learningLanguage)", style: .cancel) {
                            offeredLanguage = nil
                            keepCurrentLanguage()
                        }
                    )
                    .environmentObject(themeStore)
                }
            }
            .fullScreenCover(isPresented: $showDuplicateAlert) {
                CustomAlertView(
                    icon: "doc.on.doc",
                    iconColor: themeStore.accentBlue,
                    title: "Word already exists",
                    message: "«\(word.trimmingCharacters(in: .whitespacesAndNewlines))» is already in your dictionary.",
                    primaryButton: .init(title: "Got it", style: .primary) {
                        showDuplicateAlert = false
                    }
                )
                .environmentObject(themeStore)
            }
            .dailyLimitCover($limitKind, onClose: { dismiss() })
        }
        .overlay(alignment: .top) {
            if showOfflineToast {
                BannerToastView(
                    type: .success,
                    message: String(localized: "Saved offline — will update when connected"),
                    duration: 1.3
                )
                .zIndex(998)
            }
            if showErrorToast {
                BannerToastView(
                    type: .info,
                    message: String(localized: "Saved. Translation will update when available."),
                    duration: 2.0
                )
                .zIndex(997)
            }
        }
        .onAppear {
            let fixed = UITestSeed.isActive
            wordPlaceholder = String(localized: (fixed ? wordPlaceholders.first : wordPlaceholders.randomElement()) ?? "Enter a word")
            translationPlaceholder = String(localized: (fixed ? translationPlaceholders.first : translationPlaceholders.randomElement()) ?? "Enter translation")
            commentPlaceholder = String(localized: (fixed ? commentPlaceholders.first : commentPlaceholders.randomElement()) ?? "Add a memory hint")

            if !initialWord.isEmpty && word.isEmpty {
                word = initialWord
            }

            if !didAppear { didAppear = true }
        }
        .task {
            guard word.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(350))
            if focusedField == nil { focusedField = .word }
        }
        .onChange(of: isAdding) { _, adding in
            if adding {
                Haptics.startHeartbeat()
            } else {
                Haptics.stopHeartbeat()
            }
        }
        .onDisappear {
            Haptics.stopHeartbeat()
        }
    }

    private var addWordLabel: some View {
        HStack(spacing: 8) {
            AddPlusIcon()
            Text("Add")
                .font(themeStore.bold(17))
        }
    }

    private var wordSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormFieldLabel(title: "Word or phrase *")

            ZStack(alignment: .topLeading) {
                if word.isEmpty {
                    Text(wordPlaceholder)
                        .font(themeStore.regular(16))
                        .foregroundStyle(themeStore.secondaryText.opacity(0.5))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 19)
                }
                TextEditor(text: $word)
                    .focused($focusedField, equals: .word)
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.mainText)
                    .tint(themeStore.mainAccentColor)
                    .scrollContentBackground(.hidden)
                    .textInputAutocapitalization(.sentences)
                    .disableAutocorrection(true)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 12)
                    .frame(minHeight: 56)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.fieldFill)
            )
            .pixelFrame(themeStore)
        }
    }

    private var translationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormFieldLabel(title: "Translation")

            FormTextField(
                title: translationPlaceholder,
                text: $translation,
            )
            .focused($focusedField, equals: .translation)

            Text("Don’t know the translation? I’ll handle it for you")
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.secondaryText.opacity(0.6))
                .padding(.leading, 2)
        }
    }

    private var commentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormFieldLabel(title: "Memory hint")

            FormTextField(
                title: commentPlaceholder,
                text: $comment,
            )
            .focused($focusedField, equals: .comment)
        }
    }

    private func addWord() async {
        guard !isAdding else { return }
        let trimmedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWord.isEmpty else { return }

        let isDuplicate = store.words.contains {
            $0.fromLanguage == languageStore.learningLanguage
                && $0.word.lowercased() == trimmedWord.lowercased()
        }
        if isDuplicate {
            showDuplicateAlert = true
            return
        }

        let canUseAI = isPremium || DailyLimitsManager.canTranslate

        guard canUseAI else {
            addWordOffline(trimmedWord, closes: false)
            limitKind = .aiCards
            return
        }

        guard network.isConnected else {
            if hasSeenOfflineAlert {
                addWordOffline(trimmedWord, showToast: true)
            } else {
                showOfflineAlert = true
            }
            return
        }

        if let guessed = WordLanguageMatch.guess(word: trimmedWord, learningLanguage: languageStore.learningLanguage) {
            offeredLanguage = guessed
            pendingTranslation = nil
            return
        }

        TTSPlayer.prefetch(trimmedWord)
        isAdding = true

        do {
            let result = try await translateWithClaude(word: trimmedWord, languageStore: languageStore)

            if !isPremium {
                DailyLimitsManager.recordTranslation()
            }

            if let detected = WordLanguageMatch.catalogName(for: result.detectedLanguage),
               detected != languageStore.learningLanguage {
                await MainActor.run {
                    pendingTranslation = result
                    offeredLanguage = detected
                    isAdding = false
                }
                return
            }

            await MainActor.run {
                saveTranslated(result, word: trimmedWord)
            }
        } catch {
            #if DEBUG
            print("⚠️ Translation error: \(error.localizedDescription)")
            #endif
            await MainActor.run {
                addWordOffline(trimmedWord)
                showErrorToast = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    showErrorToast = false
                }
            }
        }

        await MainActor.run { isAdding = false }
    }

    private var languageOfferPresented: Binding<Bool> {
        Binding(
            get: { offeredLanguage != nil },
            set: { if !$0 { offeredLanguage = nil } }
        )
    }

    private func languageOfferMessage(_ offered: String) -> LocalizedStringKey {
        if offered == languageStore.nativeLanguage {
            return "\(offered) will become the language you learn. \(languageStore.learningLanguage) will be used for translations."
        }
        return "You're learning \(languageStore.learningLanguage), but this word looks like \(offered)."
    }

    private func confirmLanguageSwitch(to language: String) async {
        let trimmedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        let alreadyTranslated = pendingTranslation != nil
        await MainActor.run {
            languageStore.switchLearning(to: language)
            isAdding = true
        }
        TTSPlayer.prefetch(trimmedWord)
        do {
            let result = try await translateWithClaude(word: trimmedWord, languageStore: languageStore)
            if !isPremium && !alreadyTranslated {
                DailyLimitsManager.recordTranslation()
            }
            await MainActor.run {
                pendingTranslation = nil
                saveTranslated(result, word: trimmedWord)
                isAdding = false
            }
        } catch {
            await MainActor.run {
                pendingTranslation = nil
                addWordOffline(trimmedWord)
                showErrorToast = true
                isAdding = false
            }
        }
    }

    private func keepCurrentLanguage() {
        pendingTranslation = nil
        word = ""
        translation = ""
        comment = ""
        selectedTag = nil
        focusedField = .word
    }

    private func saveTranslated(_ result: TranslationResult, word trimmedWord: String) {
        let newWord = StoredWord(
            word: trimmedWord,
            type: result.type.lowercased(),
            translation: result.translation.isEmpty ? translation : result.translation,
            example: result.example,
            explanation: result.explanation,
            breakdown: result.breakdown,
            transcription: result.transcription,
            comment: comment,
            tag: selectedTag,
            fromLanguage: languageStore.learningLanguage,
            toLanguage: languageStore.nativeLanguage,
            examples: result.example.isEmpty ? [] : [result.example],
            collocations: result.collocations ?? [],
            synonyms: result.synonyms ?? [],
            antonyms: result.antonyms ?? [],
            mnemonic: result.mnemonic,
            forms: result.forms ?? [],
            formsResolved: result.forms != nil
        )
        store.add(newWord)
        if selectedTag != nil { DailyChallengeManager.shared.recordTaggedWordAdded() }
        dismiss()
    }

    private func addWordOffline(_ trimmedWord: String, showToast: Bool = false, closes: Bool = true) {
        let trimmedTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        let newWord = StoredWord(
            word: trimmedWord,
            type: "",
            translation: trimmedTranslation.isEmpty ? nil : trimmedTranslation,
            example: nil,
            comment: comment.isEmpty ? nil : comment,
            tag: selectedTag,
            fromLanguage: languageStore.learningLanguage,
            toLanguage: languageStore.nativeLanguage,
            needsEnrichment: trimmedTranslation.isEmpty
        )
        store.add(newWord)
        if selectedTag != nil { DailyChallengeManager.shared.recordTaggedWordAdded() }
        guard closes else { return }
        if showToast {
            showOfflineToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { dismiss() }
        } else {
            dismiss()
        }
    }

}

#Preview {
    AddWordView(store: WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
}
