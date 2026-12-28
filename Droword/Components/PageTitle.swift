import SwiftUI

struct PageTitle: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let title: Text
    var subtitle: Text?
    var eyebrow: Text?
    var size: CGFloat = 24

    var body: some View {
        VStack(spacing: 6) {
            if let eyebrow {
                eyebrow
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.mainAccentColor)
            }
            title
                .font(themeStore.display(size))
                .tracking(-0.4)
                .foregroundStyle(themeStore.mainText)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                subtitle
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    PageTitle(title: Text(verbatim: "Your path"), subtitle: Text(verbatim: "Español · A2"), eyebrow: Text(verbatim: "Grammar"))
        .padding()
        .environmentObject(ThemeStore())
}
