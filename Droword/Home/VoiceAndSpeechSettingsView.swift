import SwiftUI

struct VoiceAndSpeechSettingsView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppStorageKeys.ttsRate) private var ttsRate: Double = 1.0

    @State private var voiceList: TTSVoiceList?
    @State private var loadFailed = false
    @State private var selectedVoice = ""

    private let speedOptions: [Double] = [0.75, 0.9, 1.0, 1.25, 1.5]

    private var language: String { languageStore.learningLanguage }

    private var voiceOptions: [VoiceOption] {
        if let list = voiceList, !list.voices.isEmpty {
            return list.voices.map {
                VoiceOption(key: $0.id, title: $0.name, description: $0.character, isMale: $0.isMale)
            }
        }
        return [
            VoiceOption(key: "coral", title: String(localized: "Female voice"), description: String(localized: "Native accent"), isMale: false),
            VoiceOption(key: "verse", title: String(localized: "Male voice"), description: String(localized: "Native accent"), isMale: true),
        ]
    }

    private var selection: Binding<String> {
        Binding(
            get: {
                if let list = voiceList, !list.voices.isEmpty {
                    return TTSVoices.selectedID(stored: selectedVoice, in: list)
                }
                return TTSVoices.maleLegacyKeys.contains(selectedVoice) ? "verse" : "coral"
            },
            set: { newValue in
                selectedVoice = newValue
                UserDefaults.standard.set(newValue, forKey: AppStorageKeys.ttsVoice(for: language))
            }
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Voice & Speech")
                    .sheetTitle()

                VStack(alignment: .leading, spacing: 4) {
                    Text("Voice")
                        .font(themeStore.bold(18))
                        .foregroundStyle(.primary)

                    Text("Native speakers: \(language)")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }
                .padding(.horizontal)

                if voiceList == nil && !loadFailed {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else {
                    VoicePickerView(selectedKey: selection, options: voiceOptions)
                        .padding(.horizontal)

                    if loadFailed {
                        Text("Connect to the internet to see all voices.")
                            .font(themeStore.regular(13))
                            .foregroundStyle(themeStore.secondaryText)
                            .padding(.horizontal)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Speed")
                        .font(themeStore.bold(18))
                        .foregroundStyle(.primary)
                        .padding(.horizontal)

                    VStack(spacing: 8) {
                        ForEach(speedOptions, id: \.self) { option in
                            RadioButtonRow(
                                title: String(format: "%.2fx", option),
                                isSelected: ttsRate == option
                            ) {
                                withAnimation(.easeInOut(duration: 0.15)) { ttsRate = option }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.bottom, 20)
        }
        .background(themeStore.appBg.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                SettingsBackButton()
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .task(id: language) { await loadVoices() }
    }

    private func loadVoices() async {
        selectedVoice = AudioManager.shared.voice(for: language)
        voiceList = TTSVoices.cached(language: language)
        loadFailed = false
        do {
            let list = try await TTSVoices.fetch(language: language)
            if list.voices.isEmpty {
                loadFailed = true
            } else {
                voiceList = list
            }
        } catch {
            loadFailed = voiceList == nil
        }
    }
}

#Preview {
    NavigationStack {
        VoiceAndSpeechSettingsView()
    }
    .environmentObject(ThemeStore())
    .environmentObject(LanguageStore())
}
