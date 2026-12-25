import SwiftUI

enum ReminderInvite {
    static func suggestedTime(now: Date = Date()) -> (hour: Int, minute: Int) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hour = parts.hour ?? 12
        let minute = ((parts.minute ?? 0) / 15) * 15
        return (hour, minute)
    }

    static func timeText(hour: Int, minute: Int) -> String {
        var parts = DateComponents()
        parts.hour = hour
        parts.minute = minute
        let date = Calendar.current.date(from: parts) ?? Date()
        let text = date.formatted(date: .omitted, time: .shortened)
        return text.hasSuffix(".") ? String(text.dropLast()) : text
    }
}

private struct ReminderInviteBenefit: Identifiable {
    let id: Int
    let icon: String
    let text: LocalizedStringKey
}

struct ReminderInvitePage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let timeText: String
    let onRemind: () -> Void
    let onLater: () -> Void

    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var rowsVisible = false
    @State private var footerOpacity: Double = 0

    private let benefits: [ReminderInviteBenefit] = [
        ReminderInviteBenefit(id: 0, icon: "bolt", text: "A five-minute lesson waits for you every day."),
        ReminderInviteBenefit(id: 1, icon: "brain.head.profile", text: "Words come back right before you forget them."),
        ReminderInviteBenefit(id: 2, icon: "checkmark", text: "One nudge a day. Turn it off anytime in Settings."),
    ]

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    SoftCoverHero(
                        systemName: "calendar",
                        color: themeStore.iconAccent,
                        iconScale: iconScale
                    )

                    VStack(spacing: 8) {
                        Text("Same time tomorrow?")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text("Words stick when you come back. I'll nudge you at \(timeText).")
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 18)
                    .opacity(textOpacity)

                    VStack(spacing: 10) {
                        ForEach(Array(benefits.enumerated()), id: \.element.id) { index, benefit in
                            row(benefit)
                                .opacity(rowsVisible ? 1 : 0)
                                .offset(y: rowsVisible ? 0 : 14)
                                .animation(
                                    .spring(response: 0.45, dampingFraction: 0.82)
                                        .delay(reduceMotion ? 0 : 0.2 + Double(index) * 0.08),
                                    value: rowsVisible
                                )
                        }
                    }
                    .padding(.top, 28)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button {
                        Haptics.success()
                        onRemind()
                    } label: {
                        Text("Remind me")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    Button {
                        Haptics.softTap()
                        onLater()
                    } label: {
                        Text("Not now")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear(perform: play)
    }

    private func row(_ benefit: ReminderInviteBenefit) -> some View {
        HStack(spacing: 12) {
            StickerSymbol(systemName: benefit.icon, size: 28, color: themeStore.mainAccentColor)

            Text(benefit.text)
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.mainText.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.cardBg)
        )
    }

    private func play() {
        Haptics.encourage()
        guard !reduceMotion else {
            iconScale = 1
            textOpacity = 1
            rowsVisible = true
            footerOpacity = 1
            return
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
            iconScale = 1
        }
        withAnimation(.easeOut(duration: 0.35).delay(0.12)) {
            textOpacity = 1
        }
        Task { @MainActor in
            rowsVisible = true
            try? await Task.sleep(for: .seconds(0.5))
            withAnimation(.easeOut(duration: 0.3)) {
                footerOpacity = 1
            }
        }
    }
}

#Preview {
    ReminderInvitePage(timeText: "19:30", onRemind: {}, onLater: {})
        .environmentObject(ThemeStore())
}
