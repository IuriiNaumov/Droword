import SwiftUI

struct WordCardFace<Waves: View>: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let word: String
    var translation: String? = nil
    var type: String? = nil
    var example: AttributedString? = nil
    var transcription: String? = nil
    var comment: String? = nil
    var explanation: String? = nil
    var breakdown: String? = nil
    var tag: String? = nil
    var collocations: [String] = []
    var synonyms: [String] = []
    var antonyms: [String] = []
    var context: String? = nil
    var isExpanded: Bool = true
    var isAdding: Bool = false
    var onAdd: (() -> Void)? = nil
    var onSkip: (() -> Void)? = nil
    var onConjugation: (() -> Void)? = nil
    @ViewBuilder var waves: () -> Waves

    private static var revealTransition: AnyTransition {
        .opacity.combined(with: .offset(y: -8))
    }

    private var primaryTextColor: Color { themeStore.mainText }

    static func highlightedExample(
        _ sentence: String,
        word: String,
        forms: [String],
        themeStore: ThemeStore
    ) -> AttributedString {
        HighlightedExample.make(
            example: sentence,
            word: word,
            forms: forms,
            baseColor: UIColor(themeStore.mainText),
            highlightColor: UIColor(themeStore.accentGold),
            baseFont: themeStore.uiFont(size: 16, weight: .regular),
            highlightFont: themeStore.uiFont(size: 16, weight: .bold)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let tag, !tag.isEmpty {
                TagBadge(text: tag)
                    .padding(.bottom, 2)
            }

            HStack(alignment: .top, spacing: 8) {
                Text(word)
                    .font(themeStore.semibold(24))
                    .tracking(themeStore.isPixel ? 0 : -0.2)
                    .foregroundStyle(primaryTextColor)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                waves()
            }
            .frame(maxWidth: .infinity)

            if let transcription, !transcription.isEmpty {
                Text("[\(transcription)]")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }

            if let type, !type.isEmpty, isExpanded {
                Text(WordTypeLabel.display(type).capitalized)
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.bottom, 2)
                    .transition(Self.revealTransition)
            }

            if let translation {
                Text(translation)
                    .font(themeStore.medium(18))
                    .foregroundStyle(primaryTextColor)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isExpanded {
                expandedContent
            }

            if let onAdd {
                addRow(onAdd: onAdd)
            }
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .pixelFrame(themeStore)
    }

    @ViewBuilder
    private var expandedContent: some View {
        if let example, !example.characters.isEmpty {
            Text(example)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
                .transition(Self.revealTransition)
        }

        if let context, !context.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(themeStore.accentGold)
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Where you met it")
                        .font(themeStore.medium(13))
                        .foregroundStyle(themeStore.secondaryText)
                    Text(context)
                        .font(themeStore.regular(15))
                        .italic()
                        .foregroundStyle(primaryTextColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 2)
            .transition(Self.revealTransition)
        }

        if let explanation, !explanation.isEmpty {
            Text(explanation)
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .transition(Self.revealTransition)
        }

        if let breakdown, !breakdown.isEmpty {
            textSection("Word breakdown", text: breakdown)
        }

        if let onConjugation {
            Button {
                Haptics.softTap()
                onConjugation()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "tablecells")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Conjugation")
                        .font(themeStore.semibold(14))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(themeStore.mainAccentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule(style: .continuous).fill(themeStore.mainAccentColor.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .transition(Self.revealTransition)
        }

        listSection("Common phrases", items: collocations)
        listSection("Synonyms", items: synonyms)
        listSection("Opposites", items: antonyms)

        if let comment, !comment.isEmpty {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 14))
                    .foregroundStyle(themeStore.secondaryText.opacity(0.7))
                    .padding(.top, 2)
                Text(comment)
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)
            .transition(Self.revealTransition)
        }
    }

    private func textSection(_ title: LocalizedStringKey, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.secondaryText)
            Text(text)
                .font(themeStore.regular(15))
                .foregroundStyle(primaryTextColor)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .transition(Self.revealTransition)
    }

    @ViewBuilder
    private func listSection(_ title: LocalizedStringKey, items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.secondaryText)
                Text(items.joined(separator: "  ·  "))
                    .font(themeStore.regular(15))
                    .foregroundStyle(primaryTextColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
            .transition(Self.revealTransition)
        }
    }

    private func addRow(onAdd: @escaping () -> Void) -> some View {
        HStack {
            Button(action: onAdd) {
                HStack(spacing: 6) {
                    if isAdding {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        AddPlusIcon()
                        Text("Add")
                    }
                }
                .font(themeStore.medium(13))
                .foregroundStyle(.white)
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .background(themeStore.mainAccentColor)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isAdding)

            Spacer()

            if let onSkip {
                Button(action: onSkip) {
                    Text("Skip")
                        .font(themeStore.medium(13))
                        .foregroundStyle(themeStore.mainText)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 12)
                        .background(themeStore.secondaryButtonBg)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 10)
    }
}

#Preview {
    WordCardFace(
        word: "Bonjour",
        translation: "Привет",
        type: "interjection",
        transcription: "bɔ̃ʒuʁ",
        tag: "Travel",
        onAdd: {},
        onSkip: {}
    ) {
        SoundWavesView(isPlaying: false)
            .frame(width: 28, height: 28)
    }
    .padding()
    .environmentObject(ThemeStore())
}
