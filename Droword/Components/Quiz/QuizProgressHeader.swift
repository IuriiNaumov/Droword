import SwiftUI

struct QuizProgressHeader: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @ObservedObject var session: QuizSessionManager

    let streakScale: CGFloat
    let hasAnswered: Bool
    let isCorrect: Bool
    let reward: (id: Int, text: String)?
    var milestone: String? = nil

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(min(session.answeredCount + 1, session.total))/\(session.total)")
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.secondaryText)

                Spacer()

                if session.currentStreak >= 7 {
                    QuizComboBadge(streak: session.currentStreak, scale: streakScale, message: milestone)
                        .id("on-fire")
                        .transition(.asymmetric(
                            insertion: .modifier(
                                active: OnFireInsertModifier(active: true),
                                identity: OnFireInsertModifier(active: false)
                            ),
                            removal: .modifier(
                                active: OnFireRemoveModifier(active: true),
                                identity: OnFireRemoveModifier(active: false)
                            )
                        ))
                } else if session.currentStreak >= 3 {
                    QuizComboBadge(streak: session.currentStreak, scale: streakScale, message: milestone)
                        .id("combo")
                        .transition(.scale.combined(with: .opacity))
                } else if session.currentStreak >= 2 {
                    HStack(spacing: 4) {
                        BurningFlameIcon(size: 14)
                        Text("\(session.currentStreak)")
                            .font(themeStore.bold(14))
                            .foregroundStyle(StreakFireStyle.red)
                    }
                    .scaleEffect(streakScale)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 24)

            segmentedProgressBar
        }
        .padding(.top, 8)
        .animation(
            session.currentStreak >= 7
                ? .spring(response: 0.38, dampingFraction: 0.62)
                : .easeIn(duration: 0.32),
            value: session.currentStreak
        )
        .overlay(alignment: .topTrailing) {
            if let reward {
                FloatingRewardLabel(text: reward.text, color: themeStore.accentBlue)
                    .id(reward.id)
                    .padding(.trailing, 28)
                    .allowsHitTesting(false)
            }
        }
    }

    private var segmentedProgressBar: some View {
        QuizSegmentedBar(
            total: session.total,
            answered: session.answeredCount,
            results: session.orderedResults,
            hasAnswered: hasAnswered,
            isCorrect: isCorrect
        )
    }
}

struct QuizSegmentedBar: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let total: Int
    let answered: Int
    let results: [Bool]
    let hasAnswered: Bool
    let isCorrect: Bool
    var completed: [Bool]? = nil
    var current: Int? = nil
    var inset: CGFloat = 24

    static func steps(_ completed: [Bool], current: Int?) -> QuizSegmentedBar {
        QuizSegmentedBar(
            total: completed.count,
            answered: completed.filter { $0 }.count,
            results: [],
            hasAnswered: false,
            isCorrect: false,
            completed: completed,
            current: current,
            inset: 0
        )
    }

    var body: some View {
        Group {
            if themeStore.isDuolingo {
                GeometryReader { geo in
                    let progress = total == 0
                        ? 0
                        : CGFloat(min(answered, total)) / CGFloat(total)
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(themeStore.dividerColor)
                        Capsule(style: .continuous)
                            .fill(themeStore.accentBlue)
                            .frame(width: max(8, geo.size.width * progress))
                    }
                }
                .frame(height: 12)
            } else {
                HStack(spacing: 2) {
                    ForEach(0..<total, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(segmentColor(for: index))
                            .frame(height: 6)
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(.horizontal, inset)
        .animation(.easeInOut(duration: 0.3), value: answered)
        .animation(.easeInOut(duration: 0.3), value: hasAnswered)
    }

    private func segmentColor(for index: Int) -> Color {
        if let completed {
            if index < completed.count, completed[index] { return themeStore.successStrong }
            if index == current { return themeStore.secondaryText.opacity(0.35) }
            return themeStore.dividerColor.opacity(0.4)
        }
        if index < answered {
            if index < results.count {
                return results[index] ? themeStore.successStrong : themeStore.errorStrong
            }
            return themeStore.successStrong
        }
        if index == answered {
            if hasAnswered {
                return isCorrect ? themeStore.successStrong : themeStore.errorStrong
            }
            return themeStore.secondaryText.opacity(0.35)
        }
        return themeStore.dividerColor.opacity(0.4)
    }
}

#Preview {
    QuizProgressHeader(
        session: QuizSessionManager(),
        streakScale: 1,
        hasAnswered: false,
        isCorrect: false,
        reward: nil
    )
    .environmentObject(ThemeStore())
}

private struct OnFireInsertModifier: ViewModifier {
    var active: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? 0.35 : 1)
            .opacity(active ? 0 : 1)
            .rotationEffect(.degrees(active ? -14 : 0))
            .offset(y: active ? 8 : 0)
    }
}

private struct OnFireRemoveModifier: ViewModifier {
    var active: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? 1.22 : 1)
            .opacity(active ? 0 : 1)
            .offset(y: active ? -16 : 0)
            .blur(radius: active ? 3 : 0)
    }
}
