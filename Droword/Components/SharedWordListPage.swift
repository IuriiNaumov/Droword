import SwiftUI

struct SharedWordListPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let list: SharedWordListPayload

    @State private var addedCount: Int?
    @State private var burst = 0
    @State private var appeared = false

    private var sameLearning: Bool { list.f == languageStore.learningLanguage }
    private var sameNative: Bool { list.n == languageStore.nativeLanguage }
    private var showsTranslation: Bool { sameNative || !sameLearning }

    private var savedKeys: Set<String> {
        Set(store.words.filter { $0.fromLanguage == list.f }.map { Self.key($0.word) })
    }

    private var newWords: [SharedWordPayload] {
        let saved = savedKeys
        var seen = Set<String>()
        return list.words.filter {
            let key = Self.key($0.w)
            return !saved.contains(key) && seen.insert(key).inserted
        }
    }

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        Text("\(list.ws.count) words for you")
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
                        LanguageFlagView(language: list.f, width: 24, height: 17)
                        Text(verbatim: list.f)
                            .font(themeStore.medium(14))
                            .foregroundStyle(themeStore.secondaryText)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 28)
                    .padding(.bottom, 8)

                    VStack(spacing: 0) {
                        ForEach(Array(list.words.enumerated()), id: \.offset) { index, word in
                            if index > 0 {
                                Divider().overlay(themeStore.dividerColor)
                            }
                            row(word)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .cleanCard(themeStore: themeStore)
                    .overlay {
                        StarBurst(trigger: burst)
                            .allowsHitTesting(false)
                    }
                    .scaleEffect(appeared ? 1 : 0.96)
                    .opacity(appeared ? 1 : 0)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    if newWords.isEmpty && addedCount == nil {
                        Button {
                            Haptics.softTap()
                            dismiss()
                        } label: {
                            Text("Close")
                                .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    } else {
                        Button(action: addAll) {
                            HStack(spacing: 8) {
                                if let addedCount {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 15, weight: .bold))
                                    Text("\(addedCount) added")
                                } else {
                                    AddPlusIcon()
                                    Text("Add all \(newWords.count)")
                                }
                            }
                            .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                        .disabled(addedCount != nil)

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

    private func row(_ word: SharedWordPayload) -> some View {
        let saved = addedCount != nil || savedKeys.contains(Self.key(word.w))
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: word.w)
                    .font(themeStore.semibold(18))
                    .foregroundStyle(themeStore.mainText)
                    .fixedSize(horizontal: false, vertical: true)
                if showsTranslation, let translation = word.t {
                    Text(verbatim: translation)
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if saved {
                Text("Saved")
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
        .padding(.vertical, 12)
    }

    private var subtitle: String {
        if newWords.isEmpty && addedCount == nil {
            return String(localized: "You already have all of these in your dictionary.")
        }
        if !sameLearning {
            return String(localized: "These words are in \(list.f). You're learning \(languageStore.learningLanguage) right now, but you can still keep them.")
        }
        if !sameNative {
            return String(localized: "A friend shared them from Droword. I'll translate them into \(languageStore.nativeLanguage) when you add them.")
        }
        return String(localized: "A friend shared them from Droword. Add them and they'll show up in your lessons.")
    }

    private func addAll() {
        let words = newWords
        guard !words.isEmpty else { return }
        var needsEnrichment = false
        for payload in words {
            var word = payload.storedWord()
            if sameLearning && !sameNative {
                word.translation = nil
                word.explanation = nil
                word.toLanguage = languageStore.nativeLanguage
                word.needsEnrichment = true
            } else if !sameLearning {
                word.needsEnrichment = false
            }
            needsEnrichment = needsEnrichment || word.needsEnrichment
            store.add(word)
        }
        if needsEnrichment {
            NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
        }
        Haptics.quizMatch()
        Analytics.track("shared_list_added", ["count": Analytics.bucket(words.count), "sameLanguage": sameLearning ? "1" : "0"])
        addedCount = words.count
        burst += 1
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.5 : 1.1))
            dismiss()
        }
    }

    private static func key(_ word: String) -> String {
        word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

#Preview {
    SharedWordListPage(list: SharedWordListPayload(f: "Español", n: "Русский", ws: [
        .init(w: "la orilla", t: "берег", y: "noun", e: nil, p: nil),
        .init(w: "el atardecer", t: "закат", y: "noun", e: nil, p: nil),
        .init(w: "caminar", t: "гулять", y: "verb", e: nil, p: nil)
    ]))
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
    .environmentObject(WordsStore())
}
