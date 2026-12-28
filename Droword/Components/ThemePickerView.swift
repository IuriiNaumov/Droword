import SwiftUI

struct ThemePickerView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @State private var selectedPalette: ThemeStore.Palette
    @State private var showPremiumWall = false
    @State private var customPickerColor: Color
    @State private var showPager = false
    @State private var matchIcon: AppIconStyle?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var initialPalette: ThemeStore.Palette? = nil
    var isSheet: Bool = false

    init(initialPalette: ThemeStore.Palette? = nil, isSheet: Bool = false) {
        self.initialPalette = initialPalette
        self.isSheet = isSheet
        let start = initialPalette ?? ThemeStore.rememberedPalette()
        _selectedPalette = State(initialValue: start)
        let hex = UserDefaults.standard.string(forKey: AppStorageKeys.customThemeAccentHex) ?? ThemeStore.defaultCustomAccentHex
        _customPickerColor = State(initialValue: Color(hex: hex))
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text("App background")
                    .sheetTitle()
                Text(selectedPalette.title)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .animation(.easeOut(duration: 0.2), value: selectedPalette)
            }
            .padding(.bottom, 12)

            Group {
                if showPager {
                    TabView(selection: $selectedPalette) {
                        ForEach(availablePalettes) { palette in
                            previewStage(palette: palette)
                                .tag(palette)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .frame(maxHeight: .infinity)

            PageCapsules(
                count: availablePalettes.count,
                selection: availablePalettes.firstIndex(of: selectedPalette) ?? 0,
                activeColor: ThemeStore.previewColors(
                    for: selectedPalette,
                    customHex: themeStore.customAccentHex
                ).mainAccentColor,
                glass: selectedPalette == .glass,
                usesThemeGlass: false
            )
            .padding(.top, 4)

            setButton
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 16)
                .padding(.bottom, 28)
        }
        .background(themeStore.appBg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if isSheet {
                    CloseButton()
                } else {
                    SettingsBackButton()
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .onAppear {
            let page = initialPalette ?? themeStore.palette
            selectedPalette = page
            customPickerColor = Color(hex: themeStore.customAccentHex)
            showPager = true
        }
        .onChange(of: selectedPalette) { _, new in
            if new == .custom {
                customPickerColor = Color(hex: themeStore.customAccentHex)
            }
        }
        .fullScreenCover(item: $matchIcon, onDismiss: { dismiss() }) { icon in
            MatchIconPage(icon: icon)
                .environmentObject(themeStore)
        }
        .fullScreenCover(isPresented: $showPremiumWall) {
            PremiumView(asWall: true)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
        }
    }

    private func previewStage(palette: ThemeStore.Palette) -> some View {
        let c = ThemeStore.previewColors(
            for: palette,
            customHex: palette == .custom ? themeStore.customAccentHex : ThemeStore.defaultCustomAccentHex
        )

        return VStack(spacing: 0) {
            ThemePreviewCard(palette: palette, colors: c) {
                if palette == .custom {
                    ColorPicker("", selection: $customPickerColor, supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 44, height: 44)
                        .onChange(of: customPickerColor) { _, newColor in
                            if let hex = newColor.toHexRGB() {
                                themeStore.customAccentHex = hex
                            }
                        }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .id(palette.rawValue)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var setButton: some View {
        let isCurrent = themeStore.palette == selectedPalette
            && (selectedPalette != .custom || themeStore.customAccentHex == (customPickerColor.toHexRGB() ?? themeStore.customAccentHex))
        let c = ThemeStore.previewColors(
            for: selectedPalette,
            customHex: selectedPalette == .custom ? themeStore.customAccentHex : ThemeStore.defaultCustomAccentHex
        )
        let useDuoChrome = selectedPalette == .duolingo
        let usePixelChrome = selectedPalette == .pixel
        let accent = isCurrent ? Color(hex: "#E5E5E5") : c.mainAccentColor

        return Button(action: applySelection) {
            setButtonLabel(isCurrent: isCurrent)
                .modifier(ThemeChooseChrome(
                    accent: accent,
                    isCurrent: isCurrent,
                    useDuoChrome: useDuoChrome,
                    usePixelChrome: usePixelChrome,
                    useGlass: selectedPalette == .glass,
                    labelColor: colorScheme == .dark ? .white : .black
                ))
        }
        .buttonStyle(ThemeChoosePressStyle())
        .disabled(isCurrent && themeStore.palette == selectedPalette)
    }

    private func setButtonLabel(isCurrent: Bool) -> some View {
        HStack(spacing: 8) {
            if isCurrent && themeStore.palette == selectedPalette {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                Text("Current background")
            } else if !isPremium && selectedPalette != .colorful {
                Image(systemName: "lock")
                    .font(.system(size: 14, weight: .bold))
                Text("Choose")
            } else {
                Text("Choose")
            }
        }
    }

    private func applySelection() {
        Haptics.menuTap()
        guard isPremium || selectedPalette == .colorful else {
            showPremiumWall = true
            return
        }
        if selectedPalette == .custom, let hex = customPickerColor.toHexRGB() {
            themeStore.customAccentHex = hex
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            themeStore.set(selectedPalette)
        }
        if let icon = selectedPalette.matchingIcon,
           icon != AppIconChanger.currentStyle,
           UIApplication.shared.supportsAlternateIcons {
            matchIcon = icon
        } else {
            dismiss()
        }
    }

    private var availablePalettes: [ThemeStore.Palette] {
        ThemeStore.Palette.availableInPicker
    }
}

private struct ThemeChoosePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    NavigationStack {
        ThemePickerView(isSheet: true)
            .environmentObject(ThemeStore())
    }
}
