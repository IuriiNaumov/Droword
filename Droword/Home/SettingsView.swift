import SwiftUI
import PhotosUI

struct SettingsView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppStorageKeys.appAppearance) private var storedAppearance: String = AppAppearance.system.rawValue
    @AppStorage(AppStorageKeys.ttsVoice) private var ttsVoice: String = "coral"
    @AppStorage(AppStorageKeys.ttsRate) private var ttsRate: Double = 1.0
    @AppStorage(AppStorageKeys.userName) private var storedUserName: String = ""
    @AppStorage(AppStorageKeys.firstUseDate) private var firstUseDate: String = ""
    @AppStorage(AppStorageKeys.analyticsEnabled) private var analyticsEnabled: Bool = true
    @AppStorage(AppStorageKeys.seasonalEffectsEnabled) private var seasonalEffectsEnabled: Bool = false
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.hasUsedTrial) private var hasUsedTrial: Bool = false
    @AppStorage(AppStorageKeys.trialStartDate) private var trialStartDate: String = ""
    @AppStorage(AppStorageKeys.hasRealPurchase) private var hasRealPurchase: Bool = false
    @State private var avatarImage: UIImage?
    @State private var showAvatarPicker = false
    @State private var pendingCropImage: UIImage?
    @State private var croppable: CroppableImage?
    @State private var showPersonalDetailsSheet = false
    @State private var path = NavigationPath()
    @State private var showOnboarding = false

    private var appearance: AppAppearance {
        AppAppearance(rawValue: storedAppearance) ?? .system
    }

    private var displayName: String {
        storedUserName.isEmpty ? String(localized: "Hi there!") : storedUserName
    }

    private var trialDaysRemaining: Int? {
        guard !hasRealPurchase, hasUsedTrial else { return nil }
        return TrialPeriod.daysRemaining(startDay: trialStartDate)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: DesignSpacing.section + 4) {
                    VStack(spacing: 12) {
                        ZStack {
                            if let avatarImage {
                                Image(uiImage: avatarImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 92, height: 92)
                                    .clipShape(Circle())

                            } else {
                                AvatarPlaceholder(name: storedUserName, size: 92)

                            }

                        }
                        .onTapGesture { Haptics.menuTap(); showAvatarPicker = true }
                        .accessibilityLabel(Text("Profile photo"))
                        .accessibilityHint(Text("Tap to change your photo"))

                        Text(displayName)
                            .font(themeStore.bold(22))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, alignment: .center)

                        Text("\(usageDurationString()) with Droword")
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                    .padding(.top, 32)

                    premiumBanner
                        .padding(.horizontal, 16)

                    VStack(spacing: 20) {
                        groupedSettingsSection([
                            SettingItem(icon: "person", title: "Personal details"),
                        ]) { item in
                            if item.icon == "person" {
                                showPersonalDetailsSheet = true
                            }
                        }

                        groupedSettingsSection([
                            SettingItem(icon: "textformat.size", title: "Language Pair", value: languageStore.learningLanguage),
                            SettingItem(icon: "paintbrush", title: "App customization"),
                            SettingItem(icon: "bell", title: "Notifications"),
                            SettingItem(icon: "mic", title: "Voice & Speech"),
                            SettingItem(icon: "hand.tap", title: "Haptics"),
                            SettingItem(icon: "trophy", title: "Achievements")
                        ]) { item in
                            if item.title == "Language Pair" { path.append(SettingsDestination.language) }
                            if item.title == "App customization" { path.append(SettingsDestination.appCustomization) }
                            if item.title == "Notifications" { path.append(SettingsDestination.notifications) }
                            if item.title == "Voice & Speech" { path.append(SettingsDestination.voiceAndSpeech) }
                            if item.title == "Haptics" { path.append(SettingsDestination.haptics) }
                            if item.title == "Achievements" { path.append(SettingsDestination.achievements) }
                        }

                        groupedSettingsSection([
                            SettingItem(icon: "globe", title: "App Language")
                        ]) { _ in
                            openAppLanguageSettings()
                        }

                        groupedSettingsSection([
                            SettingItem(icon: "book.closed", title: "Dictionary")
                        ]) { _ in
                            path.append(SettingsDestination.dictionary)
                        }

                        groupedSettingsSection([
                            SettingItem(icon: "play.circle", title: "App Tour"),
                            SettingItem(icon: "sparkles", title: "What's New")
                        ]) { item in
                            if item.title == "App Tour" { showOnboarding = true }
                            if item.title == "What's New" { path.append(SettingsDestination.whatsNew) }
                        }

                        groupedSettingsSection([
                            SettingItem(icon: "hand.raised", title: "Privacy Policy", destination: .privacyPolicy),
                            SettingItem(icon: "doc.text", title: "Terms of Use", destination: .termsOfUse)
                        ]) { item in
                            if let destination = item.destination {
                                path.append(destination)
                            }
                        }

                        analyticsToggle

                        #if DEBUG
                        groupedSettingsSection([
                            SettingItem(icon: "flag", title: "Feature Flags")
                        ]) { _ in
                            path.append(SettingsDestination.featureFlags)
                        }
                        #endif
                    }

                    Spacer()
                }
                .padding(.bottom, 40)
                .iPadContentWidth(600)
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
            .navigationBarBackButtonHidden(true)
            .navigationDestination(for: SettingsDestination.self) { destination in
                switch destination {
                case .language:
                    LanguageSelectionView()
                        .environmentObject(languageStore)
                case .learningPreferences:
                    LearningPreferencesView()
                case .voiceAndSpeech:
                    VoiceAndSpeechSettingsView()
                        .environmentObject(languageStore)
                case .haptics:
                    HapticSettingsView()
                case .notifications:
                    NotificationSettingsView()
                        .environmentObject(store)
                case .dictionary:
                    DictionarySettingsView()
                        .environmentObject(store)
                        .environmentObject(languageStore)
                case .privacyPolicy:
                    PrivacyPolicyView()
                case .termsOfUse:
                    TermsOfUseView()
                case .achievements:
                    AchievementsView()
                case .theme:
                    ThemePickerView(initialPalette: themeStore.palette)
                case .fontSize:
                    FontSizePickerView()
                case .appearance:
                    AppearancePickerView()
                case .seasonalEffects:
                    SeasonalEffectsSettingsView()
                case .appCustomization:
                    AppCustomizationView()
                case .premium:
                    PremiumView()
                case .whatsNew:
                    WhatsNewView()
                case .featureFlags:
                    #if DEBUG
                    FeatureFlagsView()
                        .environmentObject(store)
                        .environmentObject(languageStore)
                    #else
                    EmptyView()
                    #endif
                default:
                    EmptyView()
                }
            }
        }
        .tint(themeStore.mainAccentColor)
        .sheet(isPresented: $showAvatarPicker, onDismiss: {
            guard let image = pendingCropImage else { return }
            pendingCropImage = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                croppable = CroppableImage(image: image)
            }
        }) {
            AvatarPickerView(
                currentImage: avatarImage,
                onPickedRaw: { image in
                    pendingCropImage = image
                },
                onRemoved: {
                    avatarImage = nil
                    deleteAvatarFromDisk()
                }
            )
            .environmentObject(themeStore)
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(DesignRadius.dialog)
            .preferredColorScheme(appearance.colorScheme)
        }
        .fullScreenCover(item: $croppable) { item in
            ImageCropperView(
                image: item.image,
                onCrop: { cropped in
                    avatarImage = cropped
                    saveAvatarToDisk(cropped)
                    croppable = nil
                },
                onCancel: {
                    croppable = nil
                }
            )
            .environmentObject(themeStore)
        }
        .sheet(isPresented: $showPersonalDetailsSheet) {
            PersonalDetailsView()
                .environmentObject(themeStore)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(DesignRadius.dialog)
                .preferredColorScheme(appearance.colorScheme)
        }

        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingReplayView()
                .environmentObject(themeStore)
        }
        .task {
            guard AppLanguage.openLanguagePair else { return }
            try? await Task.sleep(for: .milliseconds(80))
            guard AppLanguage.openLanguagePair, path.isEmpty else { return }
            AppLanguage.openLanguagePair = false
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { path.append(SettingsDestination.language) }
        }
        .onAppear {
            avatarImage = loadAvatarFromDisk()
        }
    }

    private var premiumBanner: some View {
        Button {
            path.append(SettingsDestination.premium)
        } label: {
            HStack(spacing: 14) {
                MenuSymbol(
                    systemName: "sparkle",
                    color: themeStore.accentBlue,
                    size: 22,
                    weight: .medium
                )

                if isPremium {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Droword PRO")
                            .font(themeStore.bold(16))
                            .foregroundStyle(themeStore.mainText)
                        if let days = trialDaysRemaining {
                            Text("\(days) days remaining", comment: "PRO trial days remaining in settings")
                                .font(themeStore.regular(12))
                                .foregroundStyle(themeStore.accentGold)
                        }
                    }

                    Spacer()

                    Text("Active")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)

                    DisclosureChevron()
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Droword PRO")
                            .font(themeStore.bold(16))
                            .foregroundStyle(themeStore.mainText)
                            .lineLimit(1)
                        Text("Your level grows faster")
                            .font(themeStore.regular(12))
                            .foregroundStyle(themeStore.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    Text("Upgrade")
                        .lineLimit(1)
                        .fixedSize()
                        .font(themeStore.bold(13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(themeStore.accentBlue))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isGlass ? Color.clear : themeStore.accentBlueSoft)
            )
            .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        }
        .buttonStyle(Duo3DButtonStyle())
    }

    private func groupedSettingsSection(
        _ items: [SettingItem],
        onTap: ((SettingItem) -> Void)? = nil
    ) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                Button {
                    Haptics.menuTap()
                    onTap?(item)
                } label: {
                    HStack(spacing: 14) {
                        MenuSymbol(systemName: item.icon)

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(item.title)
                                .font(themeStore.regular(17))
                                .foregroundStyle(themeStore.mainText)

                            if item.showProBadge {
                                ProPillBadge()
                                    .environmentObject(themeStore)
                            }
                        }

                        Spacer()

                        if let value = item.value {
                            Text(value)
                                .font(themeStore.regular(15))
                                .foregroundStyle(themeStore.secondaryText)
                        }

                        DisclosureChevron()
                    }
                    .padding(.vertical, 16)
                    .padding(.horizontal, 18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(scale: 0.99))
                .accessibilityIdentifier("settings.\(item.icon)")
            }
        }
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .padding(.horizontal, 16)
    }

    private var analyticsToggle: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                Haptics.menuTap()
                analyticsEnabled.toggle()
                if !analyticsEnabled {
                    Analytics.resetForOptOut()
                }
            } label: {
                HStack(spacing: 14) {
                    MenuSymbol(systemName: "chart.bar")
                    Text("Share anonymous usage stats")
                        .font(themeStore.regular(17))
                        .foregroundStyle(themeStore.mainText)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Toggle("", isOn: $analyticsEnabled)
                        .labelsHidden()
                        .tint(themeStore.mainAccentColor)
                        .allowsHitTesting(false)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
            )
            .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
            .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))

            Text("Which screens get used and where people drop off. No words, names, or contacts, and nothing tied to you.")
                .font(themeStore.regular(13))
                .foregroundStyle(themeStore.secondaryText)
                .padding(.horizontal, 18)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
    }

    private func openAppLanguageSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func usageDurationString() -> String {
        let df = DateFormatting.dayFormatter
        guard let start = df.date(from: firstUseDate), let end = df.date(from: df.string(from: Date())) else {
            return String(localized: "\(0) days")
        }
        let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: start, to: end)
        let years = max(0, comps.year ?? 0)
        let months = max(0, comps.month ?? 0)
        let days = max(0, comps.day ?? 0)

        if years >= 1 {
            if months > 0 {
                let y = String(localized: "\(years) years")
                let m = String(localized: "\(months) months")
                return "\(y) \(m)"
            } else {
                return String(localized: "\(years) years")
            }
        } else if months >= 1 {
            return String(localized: "\(months) months")
        } else {
            return String(localized: "\(days + 1) days")
        }
    }

    private func saveAvatarToDisk(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.9) else { return }
        let url = avatarFileURL()
        do {
            try data.write(to: url)
            NotificationCenter.default.post(name: .avatarDidChange, object: nil)
        } catch {
            #if DEBUG
            print("⚠️ Failed to save avatar:", error.localizedDescription)
            #endif
        }
    }

    private func loadAvatarFromDisk() -> UIImage? {
        let url = avatarFileURL()
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        let targetSize = CGSize(width: 184, height: 184)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private func deleteAvatarFromDisk() {
        let url = avatarFileURL()
        do {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
                NotificationCenter.default.post(name: .avatarDidChange, object: nil)
            }
        } catch {
            #if DEBUG
            print("⚠️ Failed to delete avatar:", error.localizedDescription)
            #endif
        }
    }

    private func avatarFileURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("user_avatar.jpg")
    }

}

#Preview {
    SettingsView()
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
}

#Preview("Light") {
    SettingsView()
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    SettingsView()
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
        .environmentObject(ThemeStore())
        .preferredColorScheme(.dark)
}
