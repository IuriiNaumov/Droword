import SwiftUI

struct PageCapsules: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme

    let count: Int
    let selection: Int
    var activeColor: Color? = nil
    var glass: Bool = false
    var usesThemeGlass: Bool = true
    var tapered: Bool = false

    var body: some View {
        HStack(spacing: tapered ? 8 : 6) {
            ForEach(0..<count, id: \.self) { index in
                if tapered {
                    dot(index: index)
                } else {
                    capsule(active: index == selection)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: selection)
    }

    private var useGlass: Bool { glass || (usesThemeGlass && themeStore.isGlass) }
    private var inactive: Color { usesThemeGlass ? themeStore.secondaryText : Color("MainGrey") }

    private func capsule(active: Bool) -> some View {
        Capsule(style: .continuous)
            .fill(fill(active: active))
            .frame(width: active ? 18 : 8, height: 8)
            .modifier(GlassCardModifier(isGlass: useGlass, shape: .capsule))
    }

    private func dot(index: Int) -> some View {
        let distance = abs(index - selection)
        let size: CGFloat = distance <= 5 ? 7 : (distance == 6 ? 5 : 3.5)
        return Circle()
            .fill(fill(active: index == selection))
            .frame(width: size, height: size)
            .frame(width: 7, height: 7)
    }

    private func fill(active: Bool) -> Color {
        let accent = activeColor ?? themeStore.mainAccentColor
        if useGlass {
            return active
                ? accent.opacity(colorScheme == .dark ? 0.45 : 0.35)
                : inactive.opacity(0.18)
        }
        return active ? accent : inactive.opacity(0.25)
    }
}

#Preview {
    VStack(spacing: 24) {
        PageCapsules(count: 5, selection: 1)
        PageCapsules(count: 10, selection: 1, usesThemeGlass: false, tapered: true)
    }
    .environmentObject(ThemeStore())
}
