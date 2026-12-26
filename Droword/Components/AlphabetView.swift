import AVFoundation
import SwiftUI

struct AlphabetView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let language: String

    @State private var synthesizer = AVSpeechSynthesizer()
    @State private var selected: AlphabetLetter?

    private var rightToLeft: Bool {
        language == "العربية" || language == "עברית"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Alphabet")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                        Text("Tap a letter to hear it.")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                    ForEach(Array((AlphabetChart.sections(for: language) ?? []).enumerated()), id: \.offset) { _, section in
                        sectionView(section)
                    }
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .solidTopEdge(themeStore.appBg)
            .background(themeStore.appBg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear { Analytics.track("alphabet_open") }
        .onDisappear { synthesizer.stopSpeaking(at: .immediate) }
    }

    private func title(_ title: AlphabetSection.Title) -> String? {
        switch title {
        case .none: return nil
        case .vowels: return String(localized: "Vowels")
        case .consonants: return String(localized: "Consonants")
        case .doubleConsonants: return String(localized: "Double consonants")
        }
    }

    private func sectionView(_ section: AlphabetSection) -> some View {
        let columns = section.columns.map { Array(repeating: GridItem(.flexible(), spacing: 8), count: $0) }
            ?? [GridItem(.adaptive(minimum: 72), spacing: 8)]
        return VStack(alignment: .leading, spacing: 10) {
            if let text = title(section.title) {
                Text(verbatim: text)
                    .font(themeStore.semibold(20))
                    .foregroundStyle(themeStore.mainText)
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(section.letters.enumerated()), id: \.offset) { _, letter in
                    if let letter {
                        cell(letter)
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
            }
            .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
        }
    }

    private func cell(_ letter: AlphabetLetter) -> some View {
        let isSelected = selected == letter
        return Button {
            speak(letter)
        } label: {
            VStack(spacing: 2) {
                Text(verbatim: letter.glyph)
                    .font(themeStore.semibold(24))
                    .foregroundStyle(themeStore.mainText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(verbatim: letter.latin)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let note = letter.note {
                    Text(verbatim: note)
                        .font(themeStore.regular(12))
                        .foregroundStyle(themeStore.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 64)
            .cleanCard(themeStore: themeStore)
            .overlay(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .stroke(themeStore.mainAccentColor, lineWidth: isSelected ? 2 : 0)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(letter.glyph), \(letter.latin)"))
        .accessibilityHint(Text("Play pronunciation"))
    }

    private func speak(_ letter: AlphabetLetter) {
        Haptics.selection()
        selected = letter
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: letter.spoken)
        utterance.voice = AVSpeechSynthesisVoice(language: SpeechListener.localeIdentifier(for: language))
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        synthesizer.speak(utterance)
    }
}
