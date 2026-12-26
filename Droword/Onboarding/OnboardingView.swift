import SwiftUI

struct OnboardingView: View {
    @Binding var isCompleted: Bool
    static var resumePage = 0
    @State private var page: Int = OnboardingView.resumePage

    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore

    @AppStorage(AppStorageKeys.userName) private var userName: String = ""
    @AppStorage(AppStorageKeys.homeQuietedV1) private var homeQuietedV1: Bool = false

    @State private var animateStage: Bool = false
    @State private var dragOffset: CGSize = .zero

    private var pages: [OnboardingPageModel] {[
        .init(
            title: "Learn the words you need",
            subtitle: "Add a word or snap a photo of a page. I'll fill in the translation and an example. Five minutes a day is enough to remember them.",
            illustrationStyle: .dictionary,
            accent: themeStore.iconAccent
        )
    ]}

    private var totalPages: Int { pages.count + 3 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                themeStore.appBg.ignoresSafeArea()

                VStack(spacing: 0) {
                    TabView(selection: $page) {
                        ForEach(pages.indices, id: \.self) { index in
                            OnboardingPageView(
                                model: pages[index],
                                animateStage: animateStage,
                                dragOffset: dragOffset,
                                containerSize: geo.size
                            )
                            .tag(index)
                            .padding(.horizontal, 28)
                            .padding(.top, 24)
                        }

                        OnboardingLanguagePage()
                            .environmentObject(languageStore)
                            .tag(pages.count)
                            .padding(.horizontal, 18)
                            .padding(.top, 24)

                        OnboardingLevelPage()
                            .environmentObject(languageStore)
                            .tag(pages.count + 1)
                            .padding(.horizontal, 18)
                            .padding(.top, 24)

                        OnboardingDetailsPage()
                            .tag(pages.count + 2)
                            .padding(.horizontal, 28)
                            .padding(.top, 24)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(.easeOut(duration: 0.25), value: page)
                    .onChange(of: page) {
                        OnboardingView.resumePage = page
                        retriggerStagedAnimation()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                let dx = value.translation.width
                                let dy = value.translation.height
                                dragOffset = CGSize(width: dx * 0.12, height: dy * 0.08)
                            }
                            .onEnded { _ in
                                withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) {
                                    dragOffset = .zero
                                }
                            }
                    )

                    controls
                        .padding(.horizontal, 28)
                        .padding(.bottom, 20)
                        .padding(.top, 8)
                }
                .iPadContentWidth(600)

                VStack {
                    HStack {
                        if page > 0 {
                            Button {
                                Haptics.menuTap()
                                withAnimation(.easeOut(duration: 0.25)) {
                                    page = max(0, page - 1)
                                }
                            } label: {
                                Image(systemName: "chevron.backward")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(themeStore.mainText)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Back"))
                            .padding(.leading, 8)
                            .padding(.top, 4)
                        }

                        Spacer()
                    }
                    Spacer()
                }
            }
        }
        .onAppear { retriggerStagedAnimation() }
    }

    private var controls: some View {
        VStack(spacing: 16) {
            PageCapsules(count: totalPages, selection: page)

            Button(action: next) {
                Text(page == totalPages - 1 ? "Get Started" : "Continue")
                    .duo3DStyle(themeStore.mainAccentColor, isDisabled: !canProceedOnCurrentPage)
            }
            .buttonStyle(Duo3DButtonStyle())
            .disabled(!canProceedOnCurrentPage)
            .accessibilityLabel(page == totalPages - 1 ? "Get Started" : "Continue")
        }
    }

    private var canProceedOnCurrentPage: Bool {
        switch page {
        case 0...(pages.count - 1):
            return true
        case pages.count:
            let native = languageStore.nativeLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
            let learning = languageStore.learningLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
            return !native.isEmpty && !learning.isEmpty && native != learning
        case pages.count + 1:
            return true
        case pages.count + 2:
            return userName.count <= 40
        default:
            return false
        }
    }

    private func next() {
        Haptics.selection()
        if page < totalPages - 1 {
            withAnimation(.easeOut(duration: 0.25)) {
                page += 1
            }
        } else {
            userName = userName.trimmingCharacters(in: .whitespacesAndNewlines)
            finish()
        }
    }

    private func finish() {
        LearningProfileStore.shared.markConfigured()
        homeQuietedV1 = true
        Haptics.success()
        withAnimation(.easeInOut(duration: 0.25)) {
            isCompleted = true
        }
    }

    private func retriggerStagedAnimation() {
        animateStage = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) {
                animateStage = true
            }
        }
    }
}

#Preview("Light") {
    OnboardingView(isCompleted: .constant(false))
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    OnboardingView(isCompleted: .constant(false))
        .preferredColorScheme(.dark)
}
