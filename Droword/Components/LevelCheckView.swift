import SwiftUI

struct LevelCheckView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @ObservedObject private var path = LearningPathStore.shared
    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable {
        case loading
        case failed
        case question(Int)
        case result
    }

    @State private var phase: Phase = .loading
    @State private var questions: [LevelCheckQuestion] = []
    @State private var answers: [(level: String, correct: Bool)] = []
    @State private var picked: String?
    @State private var estimate = "A1"
    @State private var applied = false
    @State private var burst = 0

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Level check")
                        .font(themeStore.display(28))
                        .foregroundStyle(themeStore.mainText)
                    content
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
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

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            LevelCheckLoadingView()
                .frame(minHeight: 420)
                .accessibilityIdentifier("levelcheck.loading")
        case .failed:
            Text("Couldn't load the check. Check your connection and try again.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
        case .question(let index):
            questionView(questions[index], index: index)
        case .result:
            result
        }
    }

    private func questionView(_ question: LevelCheckQuestion, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ProgressView(value: Double(index), total: Double(questions.count))
                .tint(themeStore.mainAccentColor)
            Text("\(index + 1) of \(questions.count)")
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.secondaryText)
            Text(verbatim: question.prompt)
                .font(themeStore.semibold(20))
                .foregroundStyle(themeStore.mainText)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(question.options, id: \.self) { option in
                Button {
                    guard picked == nil else { return }
                    Haptics.selection()
                    picked = option
                } label: {
                    HStack {
                        Text(verbatim: option)
                            .font(themeStore.medium(17))
                            .foregroundStyle(themeStore.mainText)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 14)
                    .padding(.horizontal, 18)
                    .background(
                        RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                            .fill(picked == option ? themeStore.mainAccentColor.opacity(0.14) : themeStore.controlFace)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                            .stroke(picked == option ? themeStore.mainAccentColor : .clear, lineWidth: 2)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(picked == option ? .isSelected : [])
            }
            Button {
                picked = ""
                next()
            } label: {
                Text("I don't know")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.secondaryText)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private var result: some View {
        let right = answers.filter(\.correct).count
        let current = languageStore.learningLevel
        return VStack(spacing: 14) {
            ZStack {
                Text(verbatim: estimate)
                    .font(themeStore.display(64))
                    .foregroundStyle(themeStore.mainAccentColor)
                StarBurst(trigger: burst)
            }
            .padding(.top, 16)
            Text("\(right) of \(answers.count) right")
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
                Button {
                    Haptics.buttonPress()
                    next()
                } label: {
                    Text("Continue")
                        .duo3DStyle(themeStore.mainAccentColor, isDisabled: picked == nil)
                }
                .buttonStyle(Duo3DButtonStyle())
                .disabled(picked == nil)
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
                phase = .failed
                return
            }
            questions = loaded.map {
                LevelCheckQuestion(level: $0.level, prompt: $0.prompt, options: $0.options.shuffled(), answer: $0.answer)
            }
            answers = []
            picked = nil
            Analytics.track("level_check_open")
            phase = .question(0)
        } catch {
            phase = .failed
        }
    }

    private func next() {
        guard case .question(let index) = phase, let picked else { return }
        let question = questions[index]
        answers.append((level: question.level, correct: picked == question.answer))
        self.picked = nil
        if index + 1 < questions.count {
            withAnimation(.easeOut(duration: 0.2)) { phase = .question(index + 1) }
        } else {
            estimate = LearningPathStore.estimateLevel(answers)
            path.record(LevelResult(
                date: Date(),
                level: estimate,
                correct: answers.filter(\.correct).count,
                total: answers.count
            ))
            StudyActivityStore.shared.recordStudy()
            Analytics.track("level_check_done", ["level": estimate])
            Haptics.success()
            withAnimation(.easeOut(duration: 0.25)) { phase = .result }
            burst += 1
        }
    }
}
