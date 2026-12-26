import SwiftUI

struct ProgressScreen: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var studyTimeTracker: StudyTimeTracker
    @ObservedObject private var path = LearningPathStore.shared

    @AppStorage(AppStorageKeys.weekStripCelebratedDay) private var weekStripCelebratedDay: String = ""
    @State private var showPath = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Your progress")
                        .sheetTitle()
                    HomeStreakStrip(
                        celebrateToday: weekStripCelebratedDay != DateFormatting.todayString,
                        celebrationDelay: .milliseconds(450),
                        onCelebrated: { weekStripCelebratedDay = DateFormatting.todayString }
                    )
                    if path.hasPath {
                        PathProgressCard {
                            Haptics.buttonPress()
                            showPath = true
                        }
                    }
                    StreakCalendarView()
                    DetailedStatsView(embedded: true)
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.bottom, 32)
                .iPadContentWidth(600)
            }
            .solidTopEdge(themeStore.appBg)
            .background(themeStore.appBg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
        }
        .onAppear { path.use(language: languageStore.learningLanguage) }
        .fullScreenCover(isPresented: $showPath) {
            LearningPathView()
                .environmentObject(store)
                .environmentObject(themeStore)
                .environmentObject(languageStore)
                .tint(themeStore.mainAccentColor)
        }
    }
}

struct PathProgressCard: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @ObservedObject private var path = LearningPathStore.shared

    var onOpen: () -> Void

    var body: some View {
        let weak = path.weakTopics()
        let openMistakes = weak.reduce(0) { $0 + $1.count }
        return Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Your path")
                        .font(themeStore.semibold(20))
                        .foregroundStyle(themeStore.mainText)
                    Spacer(minLength: 8)
                    Text(verbatim: languageStore.learningLevel)
                        .font(themeStore.semibold(14))
                        .foregroundStyle(themeStore.mainAccentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(themeStore.mainAccentColor.opacity(0.12)))
                    DisclosureChevron()
                }

                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(path.doneCount), total: Double(max(path.state.steps.count, 1)))
                        .tint(themeStore.mainAccentColor)
                    Text("\(path.doneCount) of \(path.state.steps.count) steps")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }

                if let next = path.nextStep {
                    row(icon: "map", title: String(localized: "Next step"), value: next.title)
                }
                if path.pathsDone > 0 {
                    row(icon: "flag.checkered", title: String(localized: "Paths done"), value: "\(path.pathsDone)")
                }
                if openMistakes > 0 {
                    row(icon: "arrow.triangle.2.circlepath", title: String(localized: "Work on it"), value: String(localized: "\(openMistakes) mistakes"))
                }
                if !path.state.checks.isEmpty {
                    row(
                        icon: "chart.line.uptrend.xyaxis",
                        title: String(localized: "Level check"),
                        value: path.state.checks.suffix(4).map(\.level).joined(separator: " → ")
                    )
                }
            }
            .padding(DesignSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cleanCard(themeStore: themeStore)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("progress.path")
    }

    private func row(icon: String, title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(themeStore.mainText)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(verbatim: title)
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
    }
}

#Preview {
    ProgressScreen()
        .environmentObject(WordsStore())
        .environmentObject(ThemeStore())
        .environmentObject(LanguageStore())
        .environmentObject(StudyTimeTracker.shared)
}
