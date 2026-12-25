import SwiftUI

struct BeyondWordsSection: View {
    @EnvironmentObject private var themeStore: ThemeStore

    struct Item: Identifiable {
        let id: String
        let icon: String
        let title: String
        let subtitle: String
        let action: () -> Void
    }

    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Beyond words")
                .font(themeStore.display(24))
                .foregroundStyle(themeStore.mainText)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, 16)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle()
                            .fill(themeStore.dividerColor)
                            .frame(height: 1)
                            .padding(.leading, 58)
                    }
                    Button {
                        Haptics.buttonPress()
                        item.action()
                    } label: {
                        row(item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.\(item.id)")
                }
            }
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
            )
            .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        }
    }

    private func row(_ item: Item) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.icon)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(themeStore.mainText)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title)
                    .font(themeStore.bold(16))
                    .foregroundStyle(themeStore.mainText)
                Text(verbatim: item.subtitle)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            DisclosureChevron()
        }
        .padding(DesignSpacing.md)
        .contentShape(Rectangle())
    }
}

#Preview {
    BeyondWordsSection(items: [
        .init(id: "path", icon: "map", title: "Your path", subtitle: "Step 2 of 12: Être", action: {}),
        .init(id: "reading", icon: "book.pages", title: "Reading", subtitle: "A short story from your words", action: {}),
        .init(id: "packs", icon: "rectangle.stack", title: "Word Packs", subtitle: "3 packs ready", action: {})
    ])
    .padding()
    .environmentObject(ThemeStore())
}
