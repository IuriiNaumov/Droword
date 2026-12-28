import SwiftUI

struct QuizCompletionView: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let correct: Int
    let total: Int
    var bestStreak: Int = 0
    var missedWords: [(word: String, translation: String)] = []
    var moments: [StudyMoment] = []
    var isLesson: Bool = false
    var onClose: (() -> Void)? = nil
    let onRestart: () -> Void

    private enum FinishStage {
        case zoom
        case title
        case results
    }

    @State private var stage: FinishStage = .zoom
    @State private var revealStage = 0
    @State private var windStart = Date()
    @State private var tugStart = Date.distantFuture
    @State private var introBurst = 0
    @State private var titleShown = false
    @State private var prizeFrame: CGRect = .zero
    @State private var pageSize: CGSize = .zero
    @State private var introStarted = false
    @State private var introSkipped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var percentage: Int {
        total > 0 ? Int(round(Double(correct) / Double(total) * 100)) : 0
    }

    private var inIntro: Bool { stage != .results }

    private var discY: CGFloat { prizeFrame.minY + prizeFrame.height * QuizVictoryHero.zoomAnchor.y }

    private var titleDiscY: CGFloat { pageSize.height * 0.38 }

    private var prizeOffsetY: CGFloat {
        guard prizeFrame != .zero else { return 0 }
        switch stage {
        case .zoom: return pageSize.height / 2 - discY
        case .title: return titleDiscY - discY
        case .results: return 0
        }
    }

    private var prizeScale: CGFloat {
        switch stage {
        case .zoom: return 10
        case .title: return 1.35
        case .results: return 1
        }
    }

    var body: some View {
        Group {
            if isLesson {
                completionStack
            } else {
                NavigationStack {
                    completionStack
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                if let onClose, !inIntro {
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
            themeStore.appBg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    QuizVictoryHero(
                        correct: correct,
                        total: total,
                        isActive: stage == .results,
                        onCountFinished: revealRest,
                        windStart: windStart,
                        tugStart: tugStart,
                        prizeScale: prizeScale,
                        prizeBlur: stage == .zoom ? 6 : 0,
                        prizeOffsetY: prizeOffsetY,
                        introBurst: introBurst,
                        onPrizeFrame: { prizeFrame = $0 }
                    )
                    .padding(.top, 8)
                    .zIndex(1)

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
            .scrollDisabled(inIntro)

            if inIntro {
                introTitle
                    .position(x: pageSize.width / 2, y: titleDiscY + 150)
                    .allowsHitTesting(false)

                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { skipIntro() }
            }

            if revealStage >= 1, percentage == 100 {
                ConfettiView()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .coordinateSpace(.named(QuizVictoryHero.space))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { pageSize = $0 }
        .onAppear(perform: playIntro)
    }

    private var introTitle: some View {
        VStack(spacing: 8) {
            Text(verbatim: DuoChaosCopy.finishSplash(percentage: percentage))
                .font(themeStore.display(48))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if total > 0 {
                Text("\(correct) of \(total) right")
                    .font(themeStore.medium(17))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
        .padding(.horizontal, 32)
        .scaleEffect(titleShown ? 1 : 0.5)
        .opacity(titleShown ? 1 : 0)
        .accessibilityElement(children: .combine)
    }

    private func playIntro() {
        guard !introStarted else { return }
        introStarted = true
        windStart = Date()

        if reduceMotion {
            stage = .results
            return
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            guard !introSkipped else { return }
            Haptics.sparkleTick()
            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.85)) { stage = .title }

            try? await Task.sleep(for: .milliseconds(560))
            guard !introSkipped else { return }
            tugStart = Date()
            Haptics.victorySlam()
            introBurst += 1

            try? await Task.sleep(for: .milliseconds(380))
            guard !introSkipped else { return }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { titleShown = true }
            Haptics.sparkleTick()

            try? await Task.sleep(for: .milliseconds(1500))
            guard !introSkipped else { return }
            showResults()
        }
    }

    private func skipIntro() {
        guard inIntro else { return }
        introSkipped = true
        if tugStart == .distantFuture { tugStart = Date() }
        showResults()
    }

    private func showResults() {
        Haptics.splashExit()
        withAnimation(.easeOut(duration: 0.25)) { titleShown = false }
        withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) { stage = .results }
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
            Button(action: { Haptics.buttonPress(); onRestart() }) {
                Text(isLesson ? "Once more" : "Try Again")
                    .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())

            if let onClose {
                closeButton(onClose)
            }
        }
        .padding(.horizontal, 40)
        .padding(.top, 8)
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
