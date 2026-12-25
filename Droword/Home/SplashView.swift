import SwiftUI

struct SplashView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    @State private var typed = 0
    @State private var caretOn = true
    @State private var shown = false

    private let logoSize: CGFloat = 44
    private let word = Array("droword")

    private var splashBg: Color {
        colorScheme == .dark ? .black : .white
    }

    private var inkColor: Color {
        colorScheme == .dark ? .white : Color(hex: "#16161D")
    }

    var body: some View {
        ZStack {
            splashBg.ignoresSafeArea()

            ZStack(alignment: .leading) {
                letters(count: word.count, caret: true)
                    .hidden()
                letters(count: typed, caret: caretOn)
            }
            .opacity(shown ? 1 : 0)
        }
        .allowsHitTesting(false)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Droword"))
    }

    private func letters(count: Int, caret: Bool) -> some View {
        HStack(alignment: .center, spacing: logoSize * 0.06) {
            HStack(spacing: -logoSize / 30) {
                ForEach(0..<count, id: \.self) { index in
                    Text(String(word[index]))
                        .font(themeStore.display(logoSize))
                        .foregroundStyle(inkColor)
                        .transition(.opacity.combined(with: .offset(y: logoSize * 0.12)))
                }
            }
            Capsule()
                .fill(themeStore.mainAccentColor)
                .frame(width: logoSize * 0.11, height: logoSize * 0.95)
                .opacity(caret ? 1 : 0)
        }
    }

    @MainActor
    private func play() async {
        if reduceMotion {
            typed = word.count
            withAnimation(.easeOut(duration: 0.2)) { shown = true }
            try? await Task.sleep(for: .milliseconds(650))
            onFinished()
            return
        }

        shown = true
        try? await Task.sleep(for: .milliseconds(180))
        for index in 0..<word.count {
            withAnimation(.easeOut(duration: 0.12)) { typed = index + 1 }
            try? await Task.sleep(for: .milliseconds(index == 0 ? 90 : 70))
        }
        for _ in 0..<2 {
            try? await Task.sleep(for: .milliseconds(220))
            caretOn = false
            try? await Task.sleep(for: .milliseconds(180))
            caretOn = true
        }
        try? await Task.sleep(for: .milliseconds(120))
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
