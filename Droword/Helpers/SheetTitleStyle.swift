import SwiftUI

struct SheetTitleStyle: ViewModifier {
    @EnvironmentObject private var themeStore: ThemeStore
    func body(content: Content) -> some View {
        content
            .font(themeStore.display(24))
            .tracking(-0.4)
            .foregroundStyle(themeStore.mainText)
            .multilineTextAlignment(.center)
            .padding(.top, DesignSpacing.titleTop)
            .padding(.bottom, DesignSpacing.titleBottom)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}

extension View {
    func sheetTitle() -> some View {
        modifier(SheetTitleStyle())
    }
}
