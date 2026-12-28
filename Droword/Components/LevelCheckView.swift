import SwiftUI

struct LevelCheckView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @ObservedObject private var path = LearningPathStore.shared
    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable {
        case loading
        case failed
        case question
        case result
    }

    @State private var phase: Phase = .loading
    @State private var failure: LocalizedStringKey = "Couldn't load the check. Check your connection and try again."
    @State private var plan = LevelCheckPlan(questions: [], startLevel: "A1")
    @State private var picked: String?
    @State private var estimate = "A1"
    @State private var applied = false
    @State private var burst = 0

    var body: some View {
        NavigationStack {
            Group {
                if phase == .loading {
                    LevelCheckLoadingView()
                        .accessibilityIdentifier("levelcheck.loading")
                } else {
                    CenteredPage {
                        header
                    } content: {
                        content
                    }
                }
            }
            .solidTopEdge(themeStore.appBg)
            .background(themeStore.appBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { footer }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CloseButton()
                }
            }
        }
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            PageTitle(title: Text("Level check"))
            if case .question = phase {
                progressHeader
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            EmptyView()
        case .failed:
            Text(failure)
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        case .question:
            if let question = plan.current {
                questionView(question)
                    .id(plan.answers.count)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(x: 30)),
                        removal: .opacity.combined(with: .offset(x: -30))
                    ))
            }
        case .result:
            result
        }
    }

    private func questionView(_ question: LevelCheckQuestion) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: question.prompt)
                .font(themeStore.semibold(22))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)

            VStack(spacing: 12) {
                ForEach(question.options, id: \.self) { option in
                    QuizOptionButton(
                        option: option,
                        isThisCorrect: false,
                        isSelected: picked == option,
                        hasAnswered: false,
                        capitalized: false,
                        onSelect: {
                            Haptics.selection()
                            picked = option
                        }
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: themeStore.controlRadius, style: .continuous)
                            .strokeBorder(themeStore.mainAccentColor, lineWidth: 2)
                            .opacity(picked == option ? 1 : 0)
                            .allowsHitTesting(false)
                    }
                    .accessibilityAddTraits(picked == option ? .isSelected : [])
                }
            }
        }
        .animation(.easeOut(duration: 0.15), value: picked)
    }

    private var progressHeader: some View {
        let total = max(plan.total, 1)
        let answered = plan.answers.count
        return VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "\(min(answered + 1, total))/\(total)")
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.secondaryText)
            Group {
                if themeStore.isDuolingo {
                    GeometryReader { geo in
                        let done = CGFloat(answered) / CGFloat(total)
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous).fill(themeStore.dividerColor)
                            Capsule(style: .continuous)
                                .fill(themeStore.accentBlue)
                                .frame(width: max(8, geo.size.width * done))
                        }
                    }
                    .frame(height: 12)
                } else {
                    HStack(spacing: 2) {
                        ForEach(0..<total, id: \.self) { segment in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(segmentColor(segment, answered: answered))
                                .frame(height: 6)
                        }
                    }
                    .frame(height: 6)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: answered)
        }
    }

    private func segmentColor(_ segment: Int, answered: Int) -> Color {
        if segment < answered {
            return themeStore.mainAccentColor
        }
        if segment == answered {
            return themeStore.secondaryText.opacity(0.35)
        }
        return themeStore.dividerColor.opacity(0.4)
    }

    private var result: some View {
        let right = plan.correctCount
        let current = languageStore.learningLevel
        return VStack(spacing: 14) {
            ZStack {
                Text(verbatim: estimate)
                    .font(themeStore.display(64))
                    .foregroundStyle(themeStore.mainAccentColor)
                StarBurst(trigger: burst)
            }
            Text("\(right) of \(plan.answers.count) right")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
            Text(resultLine(current: current))
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func resultLine(current: String) -> String {
        if applied {
            return String(localized: "Done. Lessons and your path now follow \(estimate).")
        }
        if estimate == current {
            return String(localized: "Right where you set it. Keep going.")
        }
        return String(localized: "You're set to \(current). Want lessons at \(estimate) instead?")
    }

    @ViewBuilder
    private var footer: some View {
        Group {
            switch phase {
            case .question:
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.buttonPress()
                        next()
                    } label: {
                        Text("Continue")
                            .duo3DStyle(themeStore.mainAccentColor, isDisabled: picked == nil)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .disabled(picked == nil)
                    .accessibilityIdentifier("levelcheck.continue")

                    Button {
                        picked = ""
                        next()
                    } label: {
                        Text("Don't know")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .accessibilityIdentifier("levelcheck.dontKnow")
                }
            case .result:
                VStack(spacing: DesignSpacing.buttonGap) {
                    if estimate != languageStore.learningLevel, !applied {
                        Button {
                            Haptics.success()
                            languageStore.learningLevel = estimate
                            applied = true
                        } label: {
                            Text("Switch to \(estimate)")
                                .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    }
                    Button {
                        dismiss()
                    } label: {
                        if estimate != languageStore.learningLevel, !applied {
                            Text("Keep \(languageStore.learningLevel)")
                                .duo3DSecondaryStyle()
                        } else {
                            Text("Done")
                                .duo3DStyle(themeStore.mainAccentColor)
                        }
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
            case .failed:
                Button {
                    Task { await load() }
                } label: {
                    Text("Try Again")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
            case .loading:
                EmptyView()
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .padding(.bottom, 8)
        .background(themeStore.appBg.opacity(phase == .loading ? 0 : 1))
    }

    private func load() async {
        phase = .loading
        do {
            let loaded = try await ClaudeLearn.levelCheck(
                learningLanguage: languageStore.learningLanguage,
                nativeLanguage: languageStore.nativeLanguage
            )
            guard !loaded.isEmpty else {
                failure = "Couldn't build the check this time. Try again."
                phase = .failed
                return
            }
            plan = LevelCheckPlan(
                questions: loaded.map {
                    LevelCheckQuestion(level: $0.level, prompt: $0.prompt, options: $0.options.shuffled(), answer: $0.answer)
                },
                startLevel: languageStore.learningLevel
            )
            guard plan.current != nil else {
                failure = "Couldn't build the check this time. Try again."
                phase = .failed
                return
            }
            picked = nil
            Analytics.track("level_check_open")
            phase = .question
        } catch {
            failure = Self.failureText(for: error)
            phase = .failed
        }
    }

    private static func failureText(for error: Error) -> LocalizedStringKey {
        switch error {
        case APIError.serverError(let status, _) where status == 429:
            return "Too many level checks for now. Try again a bit later."
        case APIError.serverError:
            return "Couldn't build the check this time. Try again."
        default:
            return "Couldn't load the check. Check your connection and try again."
        }
    }

    private func next() {
        guard phase == .question, let picked else { return }
        self.picked = nil
        withAnimation(.easeOut(duration: 0.2)) { plan.answer(picked) }
        guard plan.isFinished else { return }
        estimate = plan.estimate
        path.record(LevelResult(
            date: Date(),
            level: estimate,
            correct: plan.correctCount,
            total: plan.answers.count
        ))
        StudyActivityStore.shared.recordStudy()
        Analytics.track("level_check_done", ["level": estimate])
        Haptics.success()
        withAnimation(.easeOut(duration: 0.25)) { phase = .result }
        burst += 1
    }
}
