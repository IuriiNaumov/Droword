import SwiftUI
import AVFoundation

struct VoiceOption: Identifiable, Equatable {
    let id = UUID()
    let key: String
    let title: String
    let description: String
    var isMale = false

    static func == (lhs: VoiceOption, rhs: VoiceOption) -> Bool {
        lhs.id == rhs.id && lhs.key == rhs.key
    }
}

struct VoicePickerView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @Binding var selectedKey: String
    var options: [VoiceOption]
    @State private var previewingKey: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            group(String(localized: "Female voices"), options.filter { !$0.isMale })
            group(String(localized: "Male voices"), options.filter(\.isMale))
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ voices: [VoiceOption]) -> some View {
        if !voices.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(voices) { option in
                        row(option)
                    }
                }
            }
        }
    }

    private func row(_ option: VoiceOption) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(themeStore.secondaryText.opacity(0.18))
                    .frame(width: 22, height: 22)
                if option.key == selectedKey {
                    Circle()
                        .fill(themeStore.mainAccentColor)
                        .frame(width: 22, height: 22)
                        .transition(.scale.combined(with: .opacity))
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale.combined(with: .opacity))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(option.title)
                    .font(themeStore.medium(16))
                    .foregroundStyle(.primary)
                Text(option.description)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }
            Spacer()

            Button(action: { preview(option) }) {
                SoundWavesView(isPlaying: previewingKey == option.key)
                    .frame(width: 24, height: 24)
                    .tint(themeStore.mainText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Preview voice \(option.title)")
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .contentShape(Rectangle())
        .onTapGesture { select(option) }
    }

    private func select(_ option: VoiceOption) {
        guard option.key != selectedKey else { return }
        Haptics.menuTap()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
            selectedKey = option.key
        }
    }

    private func preview(_ option: VoiceOption) {
        let learning = languageStore.learningLanguage
        let phrase = VoicePreviewCopy.phrase(for: learning)
        Task {
            previewingKey = option.key
            await AudioManager.shared.play(text: phrase, voiceKey: option.key, language: learning)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if previewingKey == option.key { previewingKey = nil }
        }
    }
}

#Preview {
    struct Demo: View {
        @State private var key = "es-ES-ElviraNeural"
        var body: some View {
            VoicePickerView(
                selectedKey: $key,
                options: [
                    VoiceOption(key: "es-ES-ElviraNeural", title: "Elvira", description: "Warm · Friendly"),
                    VoiceOption(key: "es-ES-AlvaroNeural", title: "Álvaro", description: "Confident · Clear", isMale: true)
                ]
            )
        }
    }
    return Demo()
        .environmentObject(ThemeStore())
        .environmentObject(LanguageStore())
}
