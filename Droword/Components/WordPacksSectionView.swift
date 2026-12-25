import SwiftUI

struct WordPacksButton: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore

    let availableCount: Int

    var body: some View {
        HStack(spacing: 14) {
                Image(systemName: "rectangle.stack")
                .font(.system(size: 20, weight: .regular))
                .symbolRenderingMode(.monochrome)
                .symbolVariant(.none)
                .foregroundStyle(themeStore.mainText)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("Word Packs")
                        .font(themeStore.bold(16))
                        .foregroundStyle(themeStore.mainText)
                }

                Text(RussianPlural.packsReady(availableCount))
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }

            Spacer()

            DisclosureChevron()
        }
        .padding(DesignSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
    }
}

struct WordPacksDetailView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var store: WordsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(AppStorageKeys.hasSeenWordPacksHint) private var hasSeenHint: Bool = false

    @State private var selectedPack: WordPack?

    private var learning: String { languageStore.learningLanguage }
    private var native: String { languageStore.nativeLanguage }

    private var packs: [(pack: WordPack, remaining: Int)] {
        let saved = WordPackProgress.dictionaryKeys(store.words)
        return WordPacksData.allPacks.compactMap { pack in
            WordPackProgress.remainingCount(packID: pack.id, learning: learning, native: native, saved: saved)
                .map { (pack, $0) }
        }
    }

    private var availablePacks: [(pack: WordPack, remaining: Int)] {
        packs.filter { $0.remaining > 0 }
    }

    private var completedPacks: [(pack: WordPack, remaining: Int)] {
        packs.filter { $0.remaining == 0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    Text("Word Packs")
                        .sheetTitle()

                    if !hasSeenHint {
                        Text("Pick a pack, add the words, then practice.")
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onDisappear { hasSeenHint = true }
                    }

                    if availablePacks.isEmpty && completedPacks.isEmpty {
                        EmptyListView(
                            icon: "rectangle.stack",
                            title: String(localized: "No packs yet"),
                            subtitle: String(localized: "Packs for this language pair will show up here.")
                        )
                        .frame(minHeight: 220)
                    } else {
                        if !availablePacks.isEmpty {
                            VStack(spacing: 12) {
                                ForEach(availablePacks, id: \.pack.id) { item in
                                    packRow(item.pack, remaining: item.remaining)
                                }
                            }
                        }

                        if !completedPacks.isEmpty {
                            sectionHeader(String(localized: "Added"))
                            VStack(spacing: 12) {
                                ForEach(completedPacks, id: \.pack.id) { item in
                                    packRow(item.pack, remaining: 0)
                                }
                            }
                        }
                    }

                    HomeVisibilityHint(message: "You can hide Word Packs from Home whenever you want.")
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.bottom, 40)
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
            .fullScreenCover(item: $selectedPack) { pack in
                WordPackDetailView(pack: pack)
                    .environmentObject(themeStore)
                    .environmentObject(languageStore)
                    .environmentObject(store)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(themeStore.bold(14))
            .foregroundStyle(themeStore.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    private func packRow(_ pack: WordPack, remaining: Int) -> some View {
        let completed = remaining == 0
        return Button {
            Haptics.menuTap()
            selectedPack = pack
        } label: {
            HStack(spacing: 14) {
                Image(systemName: completed ? "checkmark" : pack.icon)
                    .font(.system(size: 20, weight: completed ? .bold : .regular))
                    .symbolRenderingMode(.monochrome)
                    .symbolVariant(.none)
                    .foregroundStyle(completed ? themeStore.successStrong : themeStore.mainText)
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 4) {
                    Text(pack.titleKey)
                        .font(themeStore.medium(16))
                        .foregroundStyle(completed ? themeStore.secondaryText : themeStore.mainText)

                    Text(pack.descriptionKey)
                        .font(themeStore.regular(13))
                        .foregroundStyle(themeStore.secondaryText)
                        .lineLimit(2)

                    if !completed {
                        Text("\(remaining) words")
                            .font(themeStore.medium(12))
                            .foregroundStyle(themeStore.mainAccentColor)
                    }
                }

                Spacer()

                if !completed {
                    DisclosureChevron()
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
            )
            .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
            .opacity(completed ? 0.75 : 1)
        }
        .buttonStyle(.plain)
        .disabled(completed)
    }
}

enum WordPacksHome {
    static func availableCount(learning: String, native: String, words: [StoredWord]) -> Int {
        let saved = WordPackProgress.dictionaryKeys(words)
        return WordPacksData.allPacks.filter {
            (WordPackProgress.remainingCount(packID: $0.id, learning: learning, native: native, saved: saved) ?? 0) > 0
        }.count
    }
}

#Preview("Button") {
    WordPacksButton(availableCount: 3)
        .padding()
        .environmentObject(ThemeStore())
        .environmentObject(LanguageStore())
}

#Preview("Detail") {
    NavigationStack {
        WordPacksDetailView()
    }
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
    .environmentObject(WordsStore())
}
