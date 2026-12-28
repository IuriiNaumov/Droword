#if DEBUG
import SwiftUI

private enum FlagScreen: Hashable {
    case wellDone
    case wordsAdded
    case studyExtras
    case proInvite
    case achievements
    case weeklyRecap
    case reminderInvite
    case reminderTime
    case limit(DailyLimitKind)
    case onboarding(OnboardingModalPreview)
    case alert(CustomAlertPreviewCase)
    case milestone(MilestonePreview)
}

private enum OnboardingModalPreview: String, CaseIterable, Identifiable {
    case firstWords
    case homeTour
    case suggestedWords

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstWords: return "First words"
        case .homeTour: return "Home & Practice tour"
        case .suggestedWords: return "Suggested Words"
        }
    }

    var icon: String {
        switch self {
        case .firstWords: return "textformat"
        case .homeTour: return "house"
        case .suggestedWords: return "wand.and.sparkles"
        }
    }
}

private enum MilestonePreview: String, CaseIterable, Identifiable {
    case words10, words25, words50, words100, words200, words500, dailyGoal, badge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .words10: return "10 words"
        case .words25: return "25 words"
        case .words50: return "50 words"
        case .words100: return "100 words"
        case .words200: return "200 words"
        case .words500: return "500 words"
        case .dailyGoal: return "Daily goal"
        case .badge: return "Badge unlocked"
        }
    }

    var milestone: MilestoneType {
        switch self {
        case .words10: return .wordCount(10)
        case .words25: return .wordCount(25)
        case .words50: return .wordCount(50)
        case .words100: return .wordCount(100)
        case .words200: return .wordCount(200)
        case .words500: return .wordCount(500)
        case .dailyGoal: return .dailyGoal
        case .badge:
            return .badge(
                id: "quiz.10",
                emoji: "📝",
                title: String(localized: "Badge unlocked!"),
                message: "Quiz Rookie — Complete 10 quizzes"
            )
        }
    }

    var wordsCount: Int {
        switch self {
        case .words10: return 10
        case .words25: return 25
        case .words50: return 50
        case .words100: return 100
        case .words200: return 200
        case .words500: return 500
        case .dailyGoal: return 22
        case .badge: return 40
        }
    }

    var daysSinceStart: Int {
        switch self {
        case .words10: return 3
        case .words25: return 10
        case .words50: return 20
        case .words100: return 40
        case .words200: return 80
        case .words500: return 200
        case .dailyGoal: return 12
        case .badge: return 20
        }
    }
}

private extension DailyLimitKind {
    static let previewCases: [DailyLimitKind] = [.voice, .aiCards, .scans, .stories]

    var previewTitle: String {
        switch self {
        case .voice: return "Voice"
        case .aiCards: return "AI cards"
        case .scans: return "Scans"
        case .stories: return "Stories"
        }
    }
}

struct FeatureFlagsView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var badgeStore: BadgeStore

    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.debugPremiumOverride) private var debugOverride: Bool = false
    @AppStorage(AppStorageKeys.hasCompletedOnboarding) private var hasCompletedOnboarding: Bool = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text(verbatim: "Feature Flags")
                    .sheetTitle()

                flagGroup {
                    toggleRow(icon: "sparkle", iconColor: themeStore.accentBlue, title: "PRO", isOn: Binding(
                        get: { isPremium },
                        set: { newValue in
                            isPremium = newValue
                            debugOverride = newValue
                        }
                    ))
                }

                flagGroup {
                    toggleRow(icon: "hand.wave", title: "Onboarding", isOn: Binding(
                        get: { !hasCompletedOnboarding },
                        set: { hasCompletedOnboarding = !$0 }
                    ))
                }

                section("Finish", note: "Well done screen after practice and today's lesson.") {
                    flagLink(.wellDone, icon: "sparkles", title: DuoChaosCopy.finishSplash(percentage: 100))
                }

                section("Onboarding modals", note: "First words, Home/Practice tour, suggested words.") {
                    ForEach(OnboardingModalPreview.allCases) { item in
                        flagLink(.onboarding(item), icon: item.icon, title: item.title)
                    }
                }

                section("Words added", note: "Page after adding words from a scan or a word pack.") {
                    flagLink(.wordsAdded, icon: "checkmark.circle", title: "3 words added")
                }

                section("Study extras", note: "After a few words, if reading, challenges, or packs are still off.") {
                    flagLink(.studyExtras, icon: "sparkles", title: "Nice work")
                }

                section("PRO invite", note: "Shown every few days when PRO is off.") {
                    flagLink(.proInvite, icon: "sparkle", title: "Want the cap off?")
                }

                section("Daily limits", note: "Page when a free daily cap runs out.") {
                    ForEach(DailyLimitKind.previewCases) { kind in
                        flagLink(.limit(kind), icon: kind.icon, title: kind.previewTitle)
                    }
                }

                section("Reminders and recap", note: "Reminder invite, reminder time, and the weekly recap.") {
                    flagLink(.reminderInvite, icon: "bell", title: "Same time tomorrow?")
                    flagLink(.reminderTime, icon: "clock", title: "Move the reminder")
                    flagLink(.weeklyRecap, icon: "calendar", title: "Weekly recap")
                }

                section("Celebrations", note: "Word count, daily goal, and badge pages.") {
                    ForEach(MilestonePreview.allCases) { item in
                        flagLink(.milestone(item), icon: "sparkles", title: item.title)
                    }
                }

                section("Achievements", note: "Achievements with every badge unlocked.") {
                    flagLink(.achievements, icon: "trophy", title: "All unlocked")
                }

                section("Alerts", note: "Confirmations and errors, opened as pages.") {
                    ForEach(CustomAlertPreviewCase.allCases) { item in
                        NavigationLink(value: FlagScreen.alert(item)) {
                            row(icon: "rectangle.portrait") {
                                Text(item.title)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.bottom, 20)
            .padding(.horizontal, DesignSpacing.screenInset)
        }
        .background(themeStore.appBg.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                SettingsBackButton()
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .navigationDestination(for: FlagScreen.self) { screen in
            FlagScreenPage(screen: screen)
                .environmentObject(themeStore)
                .environmentObject(store)
                .environmentObject(languageStore)
                .environmentObject(badgeStore)
        }
    }

    private func section<Content: View>(_ title: String, note: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title)
                .font(themeStore.bold(18))
                .foregroundStyle(themeStore.mainText)
            Text(verbatim: note)
                .font(themeStore.regular(13))
                .foregroundStyle(themeStore.secondaryText)
            flagGroup(content: content)
                .padding(.top, 4)
        }
        .padding(.top, 4)
    }

    private func flagGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
    }

    private func row<Label: View>(icon: String, iconColor: Color? = nil, @ViewBuilder label: () -> Label, @ViewBuilder trailing: () -> some View = { DisclosureChevron() }) -> some View {
        HStack(spacing: 14) {
            if let iconColor {
                MenuSymbol(systemName: icon, color: iconColor, size: 22, weight: .medium)
            } else {
                MenuSymbol(systemName: icon)
            }
            label()
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.mainText)
            Spacer()
            trailing()
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
        .background(themeStore.cardBg)
        .contentShape(Rectangle())
    }

    private func toggleRow(icon: String, iconColor: Color? = nil, title: String, isOn: Binding<Bool>) -> some View {
        row(icon: icon, iconColor: iconColor) {
            Text(verbatim: title)
        } trailing: {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(themeStore.mainAccentColor)
        }
    }

    private func flagLink(_ screen: FlagScreen, icon: String, title: String) -> some View {
        NavigationLink(value: screen) {
            row(icon: icon) {
                Text(verbatim: title)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct FlagScreenPage: View {
    @Environment(\.dismiss) private var dismiss
    let screen: FlagScreen

    var body: some View {
        if case .achievements = screen {
            AchievementsView(previewAllUnlocked: true)
        } else {
            content
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch screen {
        case .achievements:
            EmptyView()
        case .wellDone:
            QuizCompletionView(correct: 8, total: 10, bestStreak: 4, onClose: { dismiss() }, onRestart: { dismiss() })
        case .wordsAdded:
            WordsAddedPage(count: 3) { dismiss() }
        case .studyExtras:
            StudyExtrasPromptPage(showsEveryExtra: true) { dismiss() }
        case .proInvite:
            ProInvitePage(onSeePro: { dismiss() }, onLater: { dismiss() })
        case .limit(let kind):
            LimitReachedPage(kind: kind)
        case .reminderInvite:
            ReminderInvitePage(timeText: "20:00", onRemind: { dismiss() }, onLater: { dismiss() })
        case .reminderTime:
            ReminderTimePage(currentText: "12:00", suggestedText: "21:00", onMove: { dismiss() }, onKeep: { dismiss() })
        case .weeklyRecap:
            WeeklyRecapPage(
                recap: WeeklyRecap(daysStudied: 5, wordsAdded: 18, wordsLearned: 12, knownTotal: 86, hardestWord: "la orilla"),
                onClose: { dismiss() }
            )
        case .onboarding(let item):
            switch item {
            case .firstWords:
                FirstWordsView(onDone: { dismiss() }, onScan: { dismiss() }, onAddOwn: { dismiss() })
            case .homeTour:
                CoachMarkView(steps: CoachMarkCatalog.homeSteps) { dismiss() }
            case .suggestedWords:
                SuggestedWordsIntroView { dismiss() }
            }
        case .alert(let item):
            item.makeView { dismiss() }
        case .milestone(let item):
            MilestoneCelebrationView(
                milestone: item.milestone,
                wordsCount: item.wordsCount,
                daysSinceStart: item.daysSinceStart
            ) {
                dismiss()
            }
        }
    }
}

#Preview {
    NavigationStack {
        FeatureFlagsView()
    }
    .environmentObject(ThemeStore())
    .environmentObject(WordsStore())
    .environmentObject(LanguageStore())
    .environmentObject(BadgeStore())
}
#endif
