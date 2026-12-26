import SwiftUI

struct QuizTypingExercise: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let item: QuizSessionManager.QuizItem
    let hasAnswered: Bool
    let isCorrect: Bool
    let isAlmostCorrect: Bool
    let isReversed: Bool
    let shakeOffset: CGFloat
    let hintShown: Bool
    let hintText: String

    @Binding var typingInput: String
    var isInputFocused: FocusState<Bool>.Binding

    var onSubmit: () -> Void

    private var prompt: String {
        isReversed ? item.translation : item.word
    }

    private var expected: String {
        isReversed ? item.word : item.translation
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 8) {
                Text(prompt.displayCapitalized)
                    .font(themeStore.bold(28))
                    .foregroundStyle(themeStore.mainText)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)

                if !isReversed, let tr = item.transcription, !tr.isEmpty {
                    Text("[\(tr)]")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }

                Text(isReversed ? "Type the word" : "Type the translation")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText.opacity(0.7))
                    .padding(.top, 8)
            }
            .padding(.bottom, 32)

            VStack(spacing: 12) {
                FormTextField(
                    title: fieldTitle,
                    text: displayedInput,
                    status: fieldStatus,
                    isDisabled: hasAnswered,
                    autocapitalization: .never,
                    disableAutocorrection: true,
                    onSubmit: {
                        if !hasAnswered && !typingInput.trimmingCharacters(in: .whitespaces).isEmpty {
                            onSubmit()
                        }
                    },
                    externalFocus: isInputFocused
                )
                .offset(x: shakeOffset)

                if showsCorrectAnswer {
                    correctAnswerRow
                }

                feedback
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    private var fieldTitle: String {
        String(localized: "Your answer")
    }

    private var displayedInput: Binding<String> {
        Binding(
            get: { typingInput },
            set: { typingInput = $0 }
        )
    }

    private var showsCorrectAnswer: Bool {
        hasAnswered && (isAlmostCorrect || !isCorrect)
    }

    private var correctAnswerRow: some View {
        HStack(spacing: 12) {
            Text(expected.displayCapitalized)
                .font(themeStore.medium(16))
                .foregroundStyle(themeStore.successStrong.inkTone)
                .frame(maxWidth: .infinity, alignment: .leading)
            StatusMark(kind: .correct, tint: themeStore.successStrong)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? themeStore.successStrong.opacity(0.28) : themeStore.successSoft)
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
        .accessibilityElement(children: .combine)
    }

    private var fieldStatus: FormTextFieldStatus {
        guard hasAnswered else { return .normal }
        if isAlmostCorrect { return .almost }
        return isCorrect ? .correct : .wrong
    }

    private var feedback: some View {
        Group {
            if !hasAnswered && hintShown {
                QuizFeedbackBadge(
                    icon: "lightbulb",
                    text: String(localized: "Hint: \(hintText)"),
                    color: themeStore.accentGold
                )
            }

            if hasAnswered && isAlmostCorrect {
                QuizFeedbackBadge(
                    icon: "checkmark.circle.fill",
                    text: DuoChaosCopy.almost(),
                    color: themeStore.accentGold
                )
            }

            if hasAnswered && !isCorrect && !isAlmostCorrect {
                QuizFeedbackBadge(
                    icon: "xmark.circle.fill",
                    text: DuoChaosCopy.wrongReveal(expected),
                    color: themeStore.errorStrong
                )
            }

            if hasAnswered && isCorrect && !isAlmostCorrect {
                QuizCorrectFeedbackBadge()
            }
        }
    }
}

private struct QuizTypingExercisePreview: View {
    @State private var typingInput = ""
    @FocusState private var focused: Bool

    var body: some View {
        QuizTypingExercise(
            item: QuizSessionManager.QuizItem(
        id: UUID(),
        word: "hola",
        translation: "hello",
        transcription: "ˈola",
        tag: "basics",
        example: "¡Hola!"
    ),
            hasAnswered: false,
            isCorrect: false,
            isAlmostCorrect: false,
            isReversed: false,
            shakeOffset: 0,
            hintShown: false,
            hintText: "",
            typingInput: $typingInput,
            isInputFocused: $focused,
            onSubmit: {}
        )
        .environmentObject(ThemeStore())
    }
}

#Preview {
    QuizTypingExercisePreview()
}
