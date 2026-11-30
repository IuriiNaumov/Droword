import SwiftUI

struct SplashView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var shown = false
    @State private var sweep = false

    private let logoSize: CGFloat = 48

    private var splashBg: Color {
        colorScheme == .dark ? .black : .white
    }

    private var splashText: Color {
        colorScheme == .dark ? .white : .black
    }

    var body: some View {
        ZStack {
            splashBg.ignoresSafeArea()

            DrowordWordmark(size: logoSize)
                .foregroundStyle(splashText)
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, themeStore.mainAccentColor, .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.7)
                        .offset(x: sweep ? geo.size.width : -geo.size.width * 0.7)
                    }
                    .mask(DrowordWordmark(size: logoSize))
                    .opacity(reduceMotion ? 0 : 1)
                }
                .opacity(shown ? 1 : 0)
        }
        .allowsHitTesting(false)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Droword"))
    }

    @MainActor
    private func play() async {
        let fadeIn = reduceMotion ? 0.2 : 0.45
        let hold = reduceMotion ? 280 : 700
        withAnimation(.easeOut(duration: fadeIn)) {
            shown = true
        }
        if !reduceMotion {
            withAnimation(.easeInOut(duration: 1.15)) {
                sweep = true
            }
        }
        try? await Task.sleep(for: .milliseconds(Int(fadeIn * 1000) + hold))
        onFinished()
    }
}

#Preview("Light") {
    SplashView(onFinished: {})
        .environmentObject(ThemeStore())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    SplashView(onFinished: {})
        .environmentObject(ThemeStore())
        .preferredColorScheme(.dark)
}
