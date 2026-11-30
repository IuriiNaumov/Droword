import SwiftUI

struct PaletteTile: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let palette: ThemeStore.Palette
    var customHex: String = ThemeStore.defaultCustomAccentHex
    var selected: Bool = false
    var locked: Bool = false

    private var colors: [Color] {
        if palette == .custom {
            let accent = Color(hex: customHex)
            return [accent.opacity(0.35), accent]
        }
        return palette.tileColors
    }

    private var accent: Color {
        palette == .custom ? Color(hex: customHex) : palette.tileAccent
    }

    var body: some View {
        RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), Color.white.opacity(0)],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
            .frame(width: 92, height: 122)
            .overlay {
                RoundedRectangle(cornerRadius: themeStore.cardRadius - 1.5, style: .continuous)
                    .strokeBorder(selected ? accent : Color.clear, lineWidth: 1.5)
                    .padding(1.5)
            }
            .overlay {
                if locked {
                    Image(systemName: "lock")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(7)
                        .background(Circle().fill(.black.opacity(0.35)))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(7)
                }
            }
    }
}

#Preview {
    HStack {
        PaletteTile(palette: .colorful, selected: true)
        PaletteTile(palette: .duolingo, locked: true)
    }
    .padding()
    .environmentObject(ThemeStore())
}
