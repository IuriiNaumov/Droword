import SwiftUI

struct AppIconTile: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let style: AppIconStyle
    var selected: Bool = false
    var locked: Bool = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                AppIconArtwork(style: style, size: 60)
                    .overlay {
                        RoundedRectangle(cornerRadius: themeStore.chipRadius, style: .continuous)
                            .strokeBorder(selected ? themeStore.mainAccentColor : Color.clear, lineWidth: 1.5)
                    }
                    .opacity(selected ? 1 : 0.85)

                if locked {
                    Image(systemName: "lock")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(Circle().fill(.black.opacity(0.4)))
                        .padding(3)
                }
            }

            Text(style.title)
                .font(themeStore.regular(12))
                .foregroundStyle(themeStore.mainText)
                .lineLimit(1)
        }
        .frame(width: 80)
    }
}

#Preview {
    HStack {
        AppIconTile(style: .classic, selected: true)
        AppIconTile(style: .owl, locked: true)
    }
    .padding()
    .environmentObject(ThemeStore())
}
