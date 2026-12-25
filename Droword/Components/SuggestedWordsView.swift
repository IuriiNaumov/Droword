import SwiftUI

struct SuggestedWordsView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var suggested: SuggestedWordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @EnvironmentObject private var languageStore: LanguageStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var addingWordID: UUID?
    @State private var dealt: Set<UUID> = []
    @State private var titleBurst = 0
    @State private var acceptBurst = 0

    var body: some View {
        if suggested.isLoading || !suggested.suggestedWords.isEmpty || suggested.lastError != nil {
            VStack(alignment: .leading, spacing: 16) {
                Text("Suggestions")
                    .font(themeStore.display(24))
                    .foregroundStyle(themeStore.mainText)
                    .overlay {
                        StarBurst(trigger: titleBurst, radius: 70, starSize: 16)
                    }
                    .padding(.leading, 16)
                    .padding(.top, 8)

                if let lastError = suggested.lastError {
                    StatusBannerView(
                        icon: "exclamationmark.triangle",
                        iconColor: themeStore.mainText,
                        title: "Couldn't load suggestions",
                        subtitle: LocalizedStringKey(lastError),
                        useCard: true
                    )
                    .padding(.horizontal, 16)
                }

                if suggested.isLoading {
                    SuggestedWordsSkeletonView()
                        .transition(.opacity.combined(with: .scale))
                } else {
                    VStack(spacing: 16) {
                        ForEach(Array(suggested.suggestedWords.enumerated()), id: \.element.id) { index, word in
                            let isDealt = dealt.contains(word.id)
                            SelectableWordCard(
                                word: word.word.displayCapitalized,
                                translation: word.translation.displayCapitalized,
                                type: word.type,
                                transcription: word.transcription,
                                example: word.example,
                                explanation: word.explanation,
                                breakdown: word.breakdown,
                                collocations: word.collocations,
                                synonyms: word.synonyms,
                                antonyms: word.antonyms,
                                forms: word.forms,
                                isAdding: addingWordID == word.id,
                                onAdd: {
                                    guard addingWordID == nil else { return }
                                    Haptics.softTap()
                                    addingWordID = word.id
                                    Task {
                                        await suggested.accept(word, store: store, languageStore: languageStore)
                                        badgeStore.recordSuggestedWordAccepted()
                                        addingWordID = nil
                                        Haptics.quizMatch()
                                        acceptBurst += 1
                                    }
                                },
                                onSkip: {
                                    suggested.skip(word)
                                }
                            )
                            .compositingGroup()
                            .shadow(color: themeStore.accentPurple.opacity(0.35), radius: 14)
                            .shadow(color: themeStore.accentPurple.opacity(0.15), radius: 28, y: 6)
                            .opacity(isDealt ? 1 : 0)
                            .offset(y: isDealt ? 0 : 60)
                            .rotationEffect(.degrees(isDealt ? 0 : (index.isMultiple(of: 2) ? -5 : 5)))
                            .scaleEffect(isDealt ? 1 : 0.88)
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .overlay(alignment: .top) {
                        StarBurst(trigger: acceptBurst, radius: 110, starSize: 20, ringColor: themeStore.mainAccentColor)
                            .padding(.top, 40)
                    }
                }
            }
            .padding(.bottom, 8)
            .animation(.easeInOut(duration: 0.3), value: suggested.isLoading)
            .transition(.opacity.combined(with: .slide))
            .onAppear {
                if !suggested.isLoading {
                    dealt = Set(suggested.suggestedWords.map(\.id))
                }
            }
            .onChange(of: suggested.isLoading) { _, loading in
                if !loading { dealCards() }
            }
            .onChange(of: suggested.suggestedWords.map(\.id)) { _, _ in
                if !suggested.isLoading { dealCards() }
            }
        }
    }

    private func dealCards() {
        let ids = suggested.suggestedWords.map(\.id).filter { !dealt.contains($0) }
        guard !ids.isEmpty else { return }
        guard !reduceMotion else {
            dealt.formUnion(ids)
            return
        }
        titleBurst += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            for id in ids {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) {
                    _ = dealt.insert(id)
                }
                Haptics.sparkleTick()
                try? await Task.sleep(for: .milliseconds(140))
            }
        }
    }
}

extension Color {
    init(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)

        let red = Double((rgb >> 16) & 0xFF) / 255.0
        let green = Double((rgb >> 8) & 0xFF) / 255.0
        let blue = Double(rgb & 0xFF) / 255.0

        self.init(red: red, green: green, blue: blue)
    }

    init(light: String, dark: String) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light))
        })
    }

    func toHexRGB() -> String? {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0
            guard ui.getHue(&h, saturation: &s, brightness: &br, alpha: &a) else { return nil }
            let color = UIColor(hue: h, saturation: s, brightness: br, alpha: 1)
            guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
            return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        }
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

#Preview {
    let mockStore = WordsStore()
    let suggested: SuggestedWordsStore = {
        let s = SuggestedWordsStore()
        s.suggestedWords = [
            SuggestedWord(
                word: "cabeza",
                translation: "голова",
                type: "noun",
                example: "Me duele la cabeza después de estudiar mucho."
            ),
            SuggestedWord(
                word: "corazón",
                translation: "сердце",
                type: "noun",
                example: "El corazón es un órgano muy importante para el cuerpo."
            )
        ]
        return s
    }()

    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            SuggestedWordsView()
                .environmentObject(mockStore)
                .environmentObject(suggested)
                .environmentObject(LanguageStore())
                .environmentObject(ThemeStore())
                .environmentObject(BadgeStore())
                .padding(.horizontal, 20)
        }
        .padding(.vertical, 40)
    }
    .background(Color("AppBackground"))
}
