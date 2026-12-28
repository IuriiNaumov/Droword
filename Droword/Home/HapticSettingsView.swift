import SwiftUI

struct HapticSettingsView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @AppStorage(AppStorageKeys.hapticFeel) private var hapticFeel: String = HapticFeel.soft.rawValue
    @AppStorage(AppStorageKeys.soundEffects) private var soundEffects: Bool = true

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Haptics")
                    .sheetTitle()

                soundRow
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(HapticFeel.allCases) { feel in
                        hapticRow(feel)
                    }
                }
                .padding(.horizontal)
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
    }

    private var soundRow: some View {
        HStack(spacing: 14) {
            Image(systemName: "speaker.wave.2")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(themeStore.mainText)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text("Sound effects")
                    .font(themeStore.medium(16))
                    .foregroundStyle(themeStore.mainText)
                Text("Short sounds for answers and finished lessons. Quiet when the phone is on silent.")
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: $soundEffects)
                .labelsHidden()
                .tint(themeStore.mainAccentColor)
                .accessibilityLabel(Text("Sound effects"))
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .onChange(of: soundEffects) { _, isOn in
            if isOn { SoundFX.correct0.play() }
        }
    }

    private func hapticRow(_ feel: HapticFeel) -> some View {
        let selected = hapticFeel == feel.rawValue
        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(themeStore.secondaryText.opacity(0.18))
                    .frame(width: 22, height: 22)
                if selected {
                    Circle()
                        .fill(themeStore.mainAccentColor)
                        .frame(width: 22, height: 22)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(feel.title)
                    .font(themeStore.medium(16))
                    .foregroundStyle(.primary)
                Text(feel.description)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }

            Spacer()

            if feel != .off {
                Button {
                    Haptics.preview(feel)
                } label: {
                    Image(systemName: "hand.tap")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Play \(feel.title)"))
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .contentShape(Rectangle())
        .onTapGesture {
            select(feel)
        }
    }

    private func select(_ feel: HapticFeel) {
        withAnimation(.easeInOut(duration: 0.15)) {
            hapticFeel = feel.rawValue
        }
        Haptics.preview(feel)
    }
}

#Preview {
    NavigationStack {
        HapticSettingsView()
    }
    .environmentObject(ThemeStore())
}
