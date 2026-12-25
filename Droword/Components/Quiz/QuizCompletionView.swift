import SwiftUI

struct QuizCompletionView: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let correct: Int
    let total: Int
    var bestStreak: Int = 0
    var missedWords: [(word: String, translation: String)] = []
    var moments: [StudyMoment] = []
    var isLesson: Bool = false
    var nextStep: PathStep? = nil
    var onNextStep: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    let onRestart: () -> Void

    @State private var showFinishSplash = true
    @State private var revealStage = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var percentage: Int {
        total > 0 ? Int(round(Double(correct) / Double(total) * 100)) : 0
    }

    var body: some View {
        Group {
            if showFinishSplash {
                PracticeFinishBurstView(
                    accent: themeStore.mainAccentColor,
                    message: DuoChaosCopy.finishSplash(percentage: percentage)
                ) {
                    withAnimation(.easeInOut(duration: 0.7)) {
                        showFinishSplash = false
                    }
                }
            } else if isLesson {
                completionStack
            } else {
                NavigationStack {
                    completionStack
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                if let onClose {
                                    CloseButton(action: onClose)
                                }
                            }
                        }
                }
            }
        }
    }

    private var completionStack: some View {
        ZStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    QuizVictoryHero(
                        correct: correct,
                        total: total,
                        isActive: !showFinishSplash,
                        onCountFinished: revealRest
                    )
                    .padding(.top, 8)

                    titleBlock
                        .stagger(revealStage >= 1)
                    if percentage == 100 {
                        PerfectLessonBadge()
                            .stagger(revealStage >= 1)
                    }
                    if bestStreak > 0 {
                        streakRow
                            .stagger(revealStage >= 2)
                    }
                    if !moments.isEmpty {
                        momentsBlock
                            .stagger(revealStage >= 3)
                    }
                    if !missedWords.isEmpty {
                        missedBlock
                            .stagger(revealStage >= 3)
                    }
                    actionButtons
                        .stagger(revealStage >= 4)
                    Spacer(minLength: 40)
                }
            }

            if revealStage >= 1, percentage >= 70 {
                ConfettiView()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
    }

    private func revealRest() {
        if reduceMotion {
            revealStage = 4
            return
        }
        Task { @MainActor in
            for stage in 1...4 {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) {
                    revealStage = stage
                }
                if stage == 2, bestStreak > 0 { Haptics.tick() }
                try? await Task.sleep(for: .milliseconds(140))
            }
        }
    }

    private var titleBlock: some View {
        Text(isLesson ? String(localized: "Lesson done") : String(localized: "Results"))
            .sheetTitle()
            .multilineTextAlignment(.center)
            .padding(.horizontal, DesignSpacing.screenInset)
    }

    private var streakRow: some View {
        HStack(spacing: 24) {
            VStack(spacing: 4) {
                StickerIcon(art: .flame, size: 26)
                Text("\(bestStreak)")
                    .font(themeStore.bold(18))
                    .foregroundStyle(StreakFireStyle.red)
                Text("Best streak")
                    .font(themeStore.regular(11))
                    .foregroundStyle(themeStore.secondaryText)
            }
            .frame(minWidth: 70)

            statBubble(
                icon: "checkmark.circle.fill",
                value: "\(correct)",
                label: "Correct",
                color: themeStore.successStrong
            )
            statBubble(
                icon: "xmark.circle.fill",
                value: "\(total - correct)",
                label: "Missed",
                color: themeStore.errorStrong
            )
        }
        .padding(.top, 4)
    }

    private var momentsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(moments.contains(where: \.landed)
                 ? String(localized: "What landed")
                 : String(localized: "Still sticky"))
                .font(themeStore.medium(16))
                .foregroundStyle(themeStore.secondaryText)
                .padding(.horizontal, 4)

            ForEach(moments) { moment in
                VStack(alignment: .leading, spacing: 4) {
                    Text(moment.word.displayCapitalized)
                        .font(themeStore.medium(15))
                        .foregroundStyle((moment.landed ? themeStore.successStrong : themeStore.errorStrong).inkTone)
                    Text(moment.landed
                         ? String(localized: "Yesterday this was hard. Today you got it.")
                         : String(localized: "Keep this one close. It will come back tomorrow."))
                        .font(themeStore.regular(13))
                        .foregroundStyle((moment.landed ? themeStore.successStrong : themeStore.errorStrong).inkTone.opacity(0.75))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.chipRadius, style: .continuous)
                        .fill((moment.landed ? themeStore.successStrong : themeStore.errorStrong).opacity(0.1))
                )
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
    }

    private var missedBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Words to review")
                .font(themeStore.medium(16))
                .foregroundStyle(themeStore.secondaryText)
                .padding(.horizontal, 4)

            ForEach(Array(missedWords.enumerated()), id: \.offset) { _, pair in
                HStack {
                    Text(pair.word.displayCapitalized)
                        .font(themeStore.medium(15))
                        .foregroundStyle(themeStore.errorStrong.inkTone)
                    Spacer()
                    Text(pair.translation.displayCapitalized)
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.errorStrong.inkTone.opacity(0.75))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.chipRadius, style: .continuous)
                        .fill(themeStore.errorStrong.opacity(0.08))
                )
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var actionButtons: some View {
        VStack(spacing: DesignSpacing.buttonGap) {
            if isLesson, let nextStep, let onNextStep {
                nextStepCard(nextStep, action: onNextStep)
                Button(action: { Haptics.buttonPress(); onRestart() }) {
                    Text("Once more")
                        .duo3DSecondaryStyle()
                }
                .buttonStyle(Duo3DButtonStyle())
            } else {
                Button(action: { Haptics.buttonPress(); onRestart() }) {
                    Text(isLesson ? "Once more" : "Try Again")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
            }

            if let onClose {
                closeButton(onClose)
            }
        }
        .padding(.horizontal, 40)
        .padding(.top, 8)
    }

    private func nextStepCard(_ step: PathStep, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Next step · 2 min")
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.mainAccentColor)
            Text(verbatim: step.title)
                .font(themeStore.bold(20))
                .foregroundStyle(themeStore.mainText)
                .fixedSize(horizontal: false, vertical: true)
            if !step.goal.isEmpty {
                Text(verbatim: step.goal)
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Haptics.buttonPress()
                action()
            } label: {
                Text("Keep going")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.top, 2)
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private func closeButton(_ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.softTap()
            action()
        }         label: {
            Text("Close")
                .duo3DSecondaryStyle()
        }
        .buttonStyle(Duo3DButtonStyle())
    }

    private func statBubble(icon: String, value: String, label: LocalizedStringKey, color: Color) -> some View {
        VStack(spacing: 4) {
            StickerSymbol(systemName: icon, size: 26, color: color)
            Text(value)
                .font(themeStore.bold(18))
                .foregroundStyle(themeStore.mainText)
            Text(label)
                .font(themeStore.regular(11))
                .foregroundStyle(themeStore.secondaryText)
        }
        .frame(minWidth: 70)
    }
}

private extension View {
    func stagger(_ shown: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 24)
            .scaleEffect(shown ? 1 : 0.96)
    }
}

#Preview {
    QuizCompletionView(correct: 8, total: 10, bestStreak: 5, onRestart: {})
        .environmentObject(ThemeStore())
}
