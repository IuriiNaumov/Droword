import SwiftUI

struct ContentView: View {
    @AppStorage(AppStorageKeys.hasCompletedOnboarding) private var hasCompletedOnboarding: Bool = false
    @State private var showSplash = !SplashGate.skip

    var body: some View {
        ZStack {
            if !hasCompletedOnboarding {
                OnboardingView(isCompleted: $hasCompletedOnboarding)
                    .transition(.opacity)
            } else {
                HomeView()
                    .transition(.opacity)
            }

            if showSplash {
                SplashView {
                    showSplash = false
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: hasCompletedOnboarding)
        .onChange(of: hasCompletedOnboarding) { _, done in
            if done {
                Analytics.track("onboarding_done", [
                    "learning": UserDefaults.standard.string(forKey: "learningLanguage") ?? "",
                    "native": UserDefaults.standard.string(forKey: "nativeLanguage") ?? ""
                ])
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showSplash)
        .onReceive(NotificationCenter.default.publisher(for: .skipSplash)) { _ in
            showSplash = false
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(ThemeStore())
        .environmentObject(WordsStore())
        .environmentObject(LanguageStore())
}

#Preview {
    ContentView()
        .environment(\.locale, .init(identifier: "en"))
}
