import SwiftUI

struct QuizAnswerPanel: View {
    enum Outcome {
        case correct
        case almost
        case wrong
    }

    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let outcome: Outcome
    let title: String
    var answer: String? = nil
    var onContinue: () -> Void

    @State private var stickerScale: CGFloat = 0.3
    @State private var stickerTilt: Double = -30

    private var tint: Color {
        switch outcome {
        case .correct: return themeStore.successStrong
        case .almost: return themeStore.accentGold
        case .wrong: return themeStore.errorStrong
        }
    }

    private var buttonColor: Color {
        outcome == .wrong ? themeStore.errorStrong : themeStore.successStrong
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                StickerIcon(art: outcome == .wrong ? .wrong : .correct, size: 42)
                    .scaleEffect(stickerScale)
                    .rotationEffect(.degrees(stickerTilt))

                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title)
                        .font(themeStore.display(22))
                        .foregroundStyle(tint.inkTone)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)

                    if let answer, !answer.isEmpty {
                        Text("Correct answer")
                            .font(themeStore.medium(13))
                            .foregroundStyle(tint.inkTone.opacity(0.75))
                        Text(verbatim: answer)
                            .font(themeStore.bold(16))
                            .foregroundStyle(tint.inkTone)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            Button {
                Haptics.lightImpact()
                onContinue()
            } label: {
                Text("Continue")
                    .duo3DStyle(buttonColor)
            }
            .buttonStyle(Duo3DButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 24)
        .background {
            let shape = UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
            shape
                .fill(tint.opacity(themeStore.isGlass ? 0.24 : 0.16))
                .background(shape.fill(themeStore.isGlass ? Color.clear : themeStore.appBg))
                .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: 28))
                .ignoresSafeArea(edges: .bottom)
        }
        .onAppear(perform: popSticker)
    }

    private func popSticker() {
        guard !reduceMotion else {
            stickerScale = 1
            stickerTilt = outcome == .wrong ? 6 : -8
            return
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.5)) {
            stickerScale = 1
            stickerTilt = outcome == .wrong ? 6 : -8
        }
    }
}

private struct QuizFeedbackInPanelKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var quizFeedbackInPanel: Bool {
        get { self[QuizFeedbackInPanelKey.self] }
        set { self[QuizFeedbackInPanelKey.self] = newValue }
    }
}

#Preview {
    VStack(spacing: 0) {
        Spacer()
        QuizAnswerPanel(outcome: .correct, title: "Nailed it!", onContinue: {})
        QuizAnswerPanel(outcome: .wrong, title: "Missed this time", answer: "Le pain — Bread", onContinue: {})
    }
    .environmentObject(ThemeStore())
}
