import SwiftUI

struct SuggestedWordsView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var suggested: SuggestedWordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @EnvironmentObject private var languageStore: LanguageStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var addingWordID: UUID?
    @State private var expandedID: UUID?
    @State private var dealt: Set<UUID> = []
    @State private var titleBurst = 0
    @State private var acceptBurst = 0

    private var words: [SuggestedWord] {
        suggested.words(for: languageStore.learningLanguage)
    }

    var body: some View {
        if suggested.hasContent(for: languageStore.learningLanguage) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Suggestions")
                    .font(themeStore.display(24))
                    .foregroundStyle(themeStore.mainText)
                    .accessibilityAddTraits(.isHeader)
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
                }

                if suggested.isLoading {
                    SuggestedWordsSkeletonView()
                        .transition(.opacity.combined(with: .scale))
                } else if !words.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(words.enumerated()), id: \.element.id) { index, word in
                            let isDealt = dealt.contains(word.id)
                            if index > 0 {
                                Rectangle()
                                    .fill(themeStore.dividerColor)
                                    .frame(height: 1)
                                    .padding(.leading, DesignSpacing.md)
                            }
                            row(word)
                                .opacity(isDealt ? 1 : 0)
                                .offset(y: isDealt ? 0 : 24)
                                .scaleEffect(isDealt ? 1 : 0.94)
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                            .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
                    )
                    .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
                    .overlay(alignment: .top) {
                        StarBurst(trigger: acceptBurst, radius: 110, starSize: 20, ringColor: themeStore.mainAccentColor)
                            .padding(.top, 30)
                    }
                }
            }
            .padding(.bottom, 8)
            .animation(.easeInOut(duration: 0.3), value: suggested.isLoading)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: words.map(\.id))
            .transition(.opacity.combined(with: .slide))
            .onAppear {
                if !suggested.isLoading {
                    dealt = Set(words.map(\.id))
                }
            }
            .onChange(of: suggested.isLoading) { _, loading in
                if !loading { dealCards() }
            }
            .onChange(of: words.map(\.id)) { _, _ in
                if !suggested.isLoading { dealCards() }
            }
        }
    }

    private func row(_ word: SuggestedWord) -> some View {
        let expanded = expandedID == word.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    Haptics.softTap()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        expandedID = expanded ? nil : word.id
                    }
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: word.word.displayCapitalized)
                                .font(themeStore.semibold(17))
                                .foregroundStyle(themeStore.mainText)
                            Text(verbatim: word.translation.displayCapitalized)
                                .font(themeStore.regular(14))
                                .foregroundStyle(themeStore.secondaryText)
                                .lineLimit(expanded ? nil : 1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(themeStore.secondaryText.opacity(0.45))
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(expanded ? "Hide details" : "Show details"))

                WordSpeakButton(text: word.word, language: suggested.language)

                addButton(word)
            }

            if expanded {
                details(word)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.leading, DesignSpacing.md)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
    }

    private func addButton(_ word: SuggestedWord) -> some View {
        Button {
            guard addingWordID == nil else { return }
            Haptics.softTap()
            addingWordID = word.id
            Task {
                await suggested.accept(word, store: store, languageStore: languageStore)
                Analytics.track("suggestion_added")
                badgeStore.recordSuggestedWordAccepted()
                addingWordID = nil
                if expandedID == word.id { expandedID = nil }
                Haptics.quizMatch()
                acceptBurst += 1
            }
        } label: {
            ZStack {
                Circle()
                    .fill(themeStore.mainAccentColor)
                    .frame(width: 36, height: 36)
                if addingWordID == word.id {
                    ProgressView()
                        .tint(.white)
                } else {
                    AddPlusIcon(size: 15)
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(addingWordID != nil)
        .accessibilityLabel(Text("Add \(word.word.displayCapitalized)"))
    }

    @ViewBuilder
    private func details(_ word: SuggestedWord) -> some View {
        let meta = [word.transcription, word.type.map { WordTypeLabel.display($0) }]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        VStack(alignment: .leading, spacing: 8) {
            if !meta.isEmpty {
                Text(verbatim: meta.joined(separator: " · "))
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }
            if let example = word.example, !example.isEmpty {
                Text(verbatim: example)
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.mainText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let explanation = word.explanation, !explanation.isEmpty {
                Text(verbatim: explanation)
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Haptics.softTap()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    expandedID = nil
                    suggested.skip(word)
                }
            } label: {
                Text("Skip")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.trailing, 8)
        .padding(.bottom, 4)
    }

    private func dealCards() {
        let ids = words.map(\.id).filter { !dealt.contains($0) }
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
        s.language = LanguageStore().learningLanguage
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
