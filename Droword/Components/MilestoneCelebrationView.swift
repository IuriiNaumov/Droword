import SwiftUI

enum MilestoneType: Identifiable, Equatable {
    case wordCount(Int)
    case dailyGoal
    case badge(id: String, emoji: String, title: String, message: String)

    var id: String {
        switch self {
        case .wordCount(let n): return "words.\(n)"
        case .dailyGoal: return "dailyGoal"
        case .badge(let id, _, _, _): return "badge.\(id)"
        }
    }

    var emoji: String {
        switch self {
        case .wordCount(let n):
            switch n {
            case ..<25: return "🌱"
            case ..<50: return "🌿"
            case ..<100: return "🌳"
            case ..<200: return "🏆"
            case ..<500: return "👑"
            default: return "💎"
            }
        case .dailyGoal: return "🎯"
        case .badge(_, let emoji, _, _): return emoji
        }
    }

    var symbol: String {
        switch self {
        case .wordCount: return "text.book.closed"
        case .dailyGoal: return "flag.checkered"
        case .badge: return "medal"
        }
    }

    var title: String {
        switch self {
        case .wordCount(let n): return String(localized: "\(n) words!")
        case .dailyGoal: return String(localized: "Daily goal!")
        case .badge(_, _, let title, _): return title
        }
    }

    func message(wordsCount: Int, daysSinceStart: Int) -> String {
        switch self {
        case .badge(_, _, _, let message):
            return message
        default:
            break
        }
        let wordsPerWeek = daysSinceStart > 0 ? max(1, wordsCount * 7 / daysSinceStart) : wordsCount
        switch self {
        case .wordCount(let n):
            switch n {
            case ..<25:
                if wordsPerWeek >= 10 {
                    return String(localized: "You're learning \(wordsPerWeek) words a week — great pace!")
                }
                return String(localized: "You're off to a great start.")
            case ..<50:
                return String(localized: "You're learning about \(wordsPerWeek) words a week. Keep it up!")
            case ..<100:
                if daysSinceStart <= 30 {
                    return String(localized: "\(n) words in less than a month — impressive!")
                }
                return String(localized: "That's an impressive collection.")
            case ..<200:
                return String(localized: "\(n) words at \(wordsPerWeek) per week. You're becoming a true linguist.")
            case ..<500:
                return String(localized: "Half a thousand words. That's \(wordsPerWeek) words per week on average!")
            default:
                return String(localized: "\(n) words! You've reached legendary status.")
            }
        case .dailyGoal:
            return String(localized: "You've hit your target for today. Total: \(wordsCount) words.")
        case .badge:
            return ""
        }
    }
}

struct MilestoneCelebrationView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let milestone: MilestoneType
    var wordsCount: Int = 0
    var daysSinceStart: Int = 0
    let onDismiss: () -> Void

    @State private var landed = false
    @State private var squash: CGFloat = 1
    @State private var burst = 0
    @State private var showConfetti = false
    @State private var titleIn = false
    @State private var textOpacity: Double = 0
    @State private var buttonOpacity: Double = 0
    @State private var raysStart = Date()

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverCentered {
                VStack(spacing: 0) {
                    ZStack {
                        rays
                        StarBurst(trigger: burst, radius: 112, starSize: 24, ringColor: themeStore.mainAccentColor)
                        SoftCoverHero(
                            systemName: milestone.symbol,
                            color: themeStore.iconAccent,
                            animated: false
                        )
                        .scaleEffect(1.5)
                        .scaleEffect(x: 1 / squash, y: squash, anchor: .bottom)
                        .scaleEffect(landed ? 1 : 0.3)
                        .rotationEffect(.degrees(landed ? 0 : -22))
                        .offset(y: landed ? 0 : -260)
                        .opacity(landed ? 1 : 0)
                        .modifier(CelebrationFloat(active: landed && !reduceMotion))
                    }
                    .frame(height: 260)

                    VStack(spacing: 8) {
                        Text(milestone.title)
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)
                            .scaleEffect(titleIn ? 1 : 0.6)
                            .opacity(titleIn ? 1 : 0)

                        Text(milestone.message(wordsCount: wordsCount, daysSinceStart: daysSinceStart))
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                            .opacity(textOpacity)
                    }
                    .padding(.top, 18)
                }
            } footer: {
                Button {
                    Haptics.lightImpact()
                    onDismiss()
                } label: {
                    Text("Continue")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
                .opacity(buttonOpacity)
            }

            if showConfetti {
                ConfettiView()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .onAppear(perform: play)
    }

    private var rays: some View {
        TimelineView(.animation(paused: reduceMotion || !landed)) { timeline in
            let turn = reduceMotion ? 0 : timeline.date.timeIntervalSince(raysStart) * 16
            ZStack {
                ForEach(0..<12, id: \.self) { index in
                    CelebrationRay()
                        .fill(themeStore.mainAccentColor.opacity(index.isMultiple(of: 2) ? 0.16 : 0.07))
                        .rotationEffect(.degrees(Double(index) * 30))
                }
            }
            .frame(width: 340, height: 340)
            .rotationEffect(.degrees(turn))
            .mask(RadialGradient(colors: [.black, .black.opacity(0.6), .clear], center: .center, startRadius: 30, endRadius: 170))
        }
        .scaleEffect(landed ? 1 : 0.3)
        .opacity(landed ? 1 : 0)
        .allowsHitTesting(false)
    }

    private func play() {
        raysStart = Date()
        guard !reduceMotion else {
            landed = true
            titleIn = true
            textOpacity = 1
            buttonOpacity = 1
            Haptics.success()
            return
        }
        Haptics.achievementUnlocked()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeIn(duration: 0.32)) { landed = true }
            try? await Task.sleep(for: .milliseconds(320))
            burst += 1
            showConfetti = true
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { squash = 0.78 }
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(.spring(response: 0.45, dampingFraction: 0.45)) { squash = 1 }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.1)) { titleIn = true }
            withAnimation(.easeOut(duration: 0.35).delay(0.3)) { textOpacity = 1 }
            withAnimation(.easeOut(duration: 0.3).delay(0.5)) { buttonOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(600))
            burst += 1
        }
    }
}

private struct CelebrationRay: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = max(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-7), endAngle: .degrees(7), clockwise: false)
        path.closeSubpath()
        return path
    }
}

private struct CelebrationFloat: ViewModifier {
    let active: Bool
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: up ? -6 : 0)
            .onChange(of: active, initial: true) { _, isActive in
                guard isActive else { return }
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true).delay(0.8)) {
                    up = true
                }
            }
    }
}

#Preview("Words 10") {
    MilestoneCelebrationView(milestone: .wordCount(10), wordsCount: 10, daysSinceStart: 3, onDismiss: {})
        .environmentObject(ThemeStore())
}

#Preview("Words 50") {
    MilestoneCelebrationView(milestone: .wordCount(50), wordsCount: 50, daysSinceStart: 20, onDismiss: {})
        .environmentObject(ThemeStore())
}

#Preview("Words 100") {
    MilestoneCelebrationView(milestone: .wordCount(100), wordsCount: 100, daysSinceStart: 40, onDismiss: {})
        .environmentObject(ThemeStore())
}

#Preview("Daily goal") {
    MilestoneCelebrationView(milestone: .dailyGoal, wordsCount: 22, daysSinceStart: 12, onDismiss: {})
        .environmentObject(ThemeStore())
}

#Preview("Badge unlock") {
    MilestoneCelebrationView(
        milestone: .badge(
            id: "quiz.10",
            emoji: "📝",
            title: String(localized: "Badge unlocked!"),
            message: "Quiz Rookie — Complete 10 quizzes"
        ),
        onDismiss: {}
    )
    .environmentObject(ThemeStore())
}
