import SwiftUI

struct AvatarPlaceholder: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let name: String
    var size: CGFloat = 58

    private var initial: String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return nil }
        return String(first).uppercased()
    }

    var body: some View {
        Circle()
            .fill(themeStore.mainAccentColor.opacity(0.16))
            .frame(width: size, height: size)
            .overlay {
                if let initial {
                    Text(initial)
                        .font(themeStore.display(size * 0.42))
                        .foregroundStyle(themeStore.mainAccentColor)
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.4, weight: .semibold))
                        .foregroundStyle(themeStore.mainAccentColor)
                }
            }
    }
}

#Preview {
    HStack(spacing: 20) {
        AvatarPlaceholder(name: "Alex")
        AvatarPlaceholder(name: "")
        AvatarPlaceholder(name: "Юрий", size: 92)
    }
    .padding()
    .environmentObject(ThemeStore())
}
