import SwiftUI

struct DailyLessonCard: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let plan: DailyLessonPlan
    var onStart: () -> Void
    var onQuickStart: (() -> Void)? = nil
    var onListen: (() -> Void)? = nil
    var onUseWords: (() -> Void)? = nil
    var onAddWords: (() -> Void)? = nil
    var onDismissDone: (() -> Void)? = nil
    var pathLine: String? = nil
    var onOpenPath: (() -> Void)? = nil
    var celebrate: Bool = false
    var onCelebrated: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cardScale: CGFloat = 1
    @State private var heartScale: CGFloat = 1
    @State private var glow = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var burst = 0
    @State private var celebrating = false
    @State private var celebrationTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(plan.title)
                            .font(themeStore.bold(22))
                            .foregroundStyle(themeStore.mainText)

                        if plan.isDone {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(themeStore.mainText)
                                .scaleEffect(heartScale)
                                .background {
                                    StarBurst(trigger: burst, radius: 48, starSize: 14, ringColor: themeStore.mainAccentColor)
                                }
                                .accessibilityHidden(true)
                        }
                    }

                    if !plan.subtitle.isEmpty {
                        Text(plan.subtitle)
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    if !plan.isDone, plan.canStart {
                        Text("~\(plan.minutes) min")
                            .font(themeStore.bold(13))
                            .foregroundStyle(themeStore.isPixel || (themeStore.isDuolingo && !themeStore.isGlass) ? Color.white : themeStore.mainAccentColor)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background {
                                if themeStore.isPixel {
                                    let face = themeStore.mainAccentColor
                                    let radius = themeStore.chipRadius
                                    ZStack {
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(themeStore.pixelShadow)
                                            .offset(x: 2, y: 2)
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(face)
                                            .overlay {
                                                RoundedRectangle(cornerRadius: radius, style: .continuous)
                                                    .strokeBorder(themeStore.pixelInk, lineWidth: 2)
                                            }
                                    }
                                } else if themeStore.isDuolingo && !themeStore.isGlass {
                                    let face = themeStore.mainAccentColor
                                    let radius = themeStore.chipRadius
                                    ZStack {
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(darkerShade(of: face, by: 0.16))
                                            .offset(y: 2)
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(face)
                                    }
                                } else {
                                    Capsule(style: .continuous)
                                        .fill(themeStore.mainAccentColor.opacity(0.14))
                                }
                            }
                            .padding(.bottom, themeStore.isPixel || (themeStore.isDuolingo && !themeStore.isGlass) ? 2 : 0)
                            .padding(.trailing, themeStore.isPixel ? 2 : 0)
                    }

                    if plan.isDone {
                        Button {
                            Haptics.softTap()
                            withAnimation(.easeOut(duration: 0.25)) {
                                onDismissDone?()
                            }
                        } label: {
                            MenuSymbol(
                                systemName: "xmark",
                                color: themeStore.secondaryText.opacity(0.45),
                                size: 14,
                                weight: .semibold,
                                frameSize: 28
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Close"))
                    }
                }
            }

            if !plan.isDone, plan.canStart, plan.slippingCount > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                    Text(slippingLine)
                        .font(themeStore.semibold(13))
                        .foregroundStyle(themeStore.mainText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }

            if plan.isDone {
                doneExtras
            } else if !plan.topicLabels.isEmpty, plan.canStart {
                HStack(spacing: 6) {
                    ForEach(plan.topicLabels, id: \.self) { label in
                        Text(label)
                            .font(themeStore.medium(12))
                            .foregroundStyle(themeStore.isPixel ? themeStore.mainText : (themeStore.isDuolingo ? Color.white : themeStore.mainText))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background {
                                if themeStore.isPixel {
                                    let radius = themeStore.chipRadius
                                    ZStack {
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(themeStore.pixelShadow)
                                            .offset(x: 2, y: 2)
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(themeStore.cardBg)
                                            .overlay {
                                                RoundedRectangle(cornerRadius: radius, style: .continuous)
                                                    .strokeBorder(themeStore.pixelInk, lineWidth: 2)
                                            }
                                    }
                                } else if themeStore.isDuolingo && !themeStore.isGlass {
                                    let face = themeStore.mainAccentColor
                                    let radius = themeStore.chipRadius
                                    ZStack {
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(darkerShade(of: face, by: 0.16))
                                            .offset(y: 2)
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .fill(face)
                                    }
                                } else {
                                    Capsule(style: .continuous)
                                        .fill(themeStore.dividerColor.opacity(0.55))
                                }
                            }
                            .padding(.bottom, themeStore.isPixel || themeStore.isDuolingo ? 2 : 0)
                            .padding(.trailing, themeStore.isPixel ? 2 : 0)
                    }
                }
            }

            if !plan.isDone {
                let ctaLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: DesignSpacing.buttonGap))
                    : AnyLayout(HStackLayout(spacing: DesignSpacing.buttonGap))
                ctaLayout {
                    Button {
                        Haptics.buttonPress()
                        if plan.canStart {
                            onStart()
                        } else {
                            onAddWords?()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if plan.canStart {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 14, weight: .bold))
                            } else {
                                AddPlusIcon()
                            }
                            Text(ctaTitle)
                                .font(themeStore.bold(16))
                        }
                        .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())

                    if plan.canStart, let onListen {
                        Button {
                            Haptics.softTap()
                            onListen()
                        } label: {
                            if dynamicTypeSize.isAccessibilitySize {
                                HStack(spacing: 8) {
                                    Image(systemName: "headphones")
                                        .font(.system(size: 18, weight: .semibold))
                                    Text("Listen with headphones")
                                }
                                .duo3DSecondaryStyle()
                            } else {
                                Image(systemName: "headphones")
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(height: 20)
                                    .duo3DSecondaryStyle()
                                    .frame(width: 60)
                            }
                        }
                        .buttonStyle(Duo3DButtonStyle())
                        .accessibilityLabel(Text("Listen with headphones"))
                    }
                }

                if plan.canGoQuick, let onQuickStart {
                    Button {
                        Haptics.softTap()
                        onQuickStart()
                    } label: {
                        Text("Short on time? 2-minute round")
                            .font(themeStore.semibold(14))
                            .foregroundStyle(themeStore.mainAccentColor)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, -4)
                }
            } else if let onUseWords {
                Button {
                    Haptics.buttonPress()
                    onUseWords()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("Bonus: use today's words")
                            .font(themeStore.bold(16))
                    }
                    .duo3DSecondaryStyle()
                }
                .buttonStyle(Duo3DButtonStyle())
            }

            if let pathLine, let onOpenPath, plan.canStart || plan.isDone {
                Button {
                    Haptics.softTap()
                    onOpenPath()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "map")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(themeStore.mainText)
                            .accessibilityHidden(true)
                        Text(verbatim: pathLine)
                            .font(themeStore.medium(14))
                            .foregroundStyle(themeStore.mainText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(themeStore.secondaryText)
                            .accessibilityHidden(true)
                    }
                    .padding(.top, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Your path"))
            }
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.mainAccentColor.opacity(glow ? 0.12 : 0))
                .overlay(
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .strokeBorder(themeStore.mainAccentColor.opacity(glow ? 1 : 0), lineWidth: 2)
                )
                .allowsHitTesting(false)
        }
        .overlay {
            if !plan.isDone {
                StarBurst(trigger: burst, radius: 130, starSize: 20, ringColor: themeStore.mainAccentColor)
            }
        }
        .pixelFrame(themeStore)
        .scaleEffect(cardScale)
        .onChange(of: celebrate, initial: true) { _, ready in
            if ready {
                playCelebration()
            } else if celebrating {
                celebrationTask?.cancel()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(plan.subtitle.isEmpty ? plan.title : "\(plan.title). \(plan.subtitle)"))
    }

    private func playCelebration() {
        guard !celebrating else { return }
        celebrating = true
        guard !reduceMotion else {
            Haptics.success()
            onCelebrated?()
            return
        }
        if plan.isDone { heartScale = 0 }
        celebrationTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else {
                heartScale = 1
                celebrating = false
                return
            }
            Haptics.lessonComplete()
            withAnimation(.easeInOut(duration: 0.5)) { cardScale = 0.95 }
            try? await Task.sleep(for: .milliseconds(600))
            burst += 1
            withAnimation(.spring(response: 0.32, dampingFraction: 0.45)) {
                cardScale = 1.04
                heartScale = 1.6
                glow = true
            }
            try? await Task.sleep(for: .milliseconds(220))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                cardScale = 1
                heartScale = 1
            }
            try? await Task.sleep(for: .milliseconds(280))
            burst += 1
            withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) { heartScale = 1.35 }
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { heartScale = 1 }
            withAnimation(.easeOut(duration: 0.8)) { glow = false }
            celebrating = false
            onCelebrated?()
        }
    }

    private var ctaTitle: LocalizedStringKey {
        if plan.canStart { return "Start today's lesson" }
        return "Add words to start"
    }

    @ViewBuilder
    private var doneExtras: some View {
        if plan.nextReviewCount > 0, let date = plan.nextReviewDate {
            HStack(spacing: 8) {
                Image(systemName: "timer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(themeStore.mainText)
                Text(wordsReadyLine(count: plan.nextReviewCount, date: date))
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.mainText)
            }
        } else if !plan.tomorrowWords.isEmpty {
            Text(plan.tomorrowWords.prefix(4).map(\.displayCapitalized).joined(separator: "  ·  "))
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.mainText)
        }
    }

    private var slippingLine: String {
        String(localized: "\(plan.slippingCount) words are slipping away — save them")
    }

    private func wordsReadyLine(count: Int, date: Date) -> String {
        let time = timeUntil(date)
        if RussianPlural.prefersRussian {
            let noun = RussianPlural.words(count)
            let verb = RussianPlural.form(count: count, one: "будет готово", few: "будут готовы", many: "будут готовы")
            return "\(count) \(noun) \(verb) через \(time)"
        }
        return String(localized: "\(count) words ready in \(time)")
    }

    private func timeUntil(_ date: Date) -> String {
        let seconds = max(0, date.timeIntervalSince(Date()))
        let minutes = Int(seconds / 60)
        if minutes < 60 {
            let m = max(1, minutes)
            if RussianPlural.prefersRussian {
                let unit = RussianPlural.form(count: m, one: "минуту", few: "минуты", many: "минут")
                return "\(m) \(unit)"
            }
            return String(localized: "\(m) min")
        }
        let hours = minutes / 60
        if hours < 24 {
            if RussianPlural.prefersRussian {
                let unit = RussianPlural.form(count: hours, one: "час", few: "часа", many: "часов")
                return "\(hours) \(unit)"
            }
            return String(localized: "\(hours) h")
        }
        let days = hours / 24
        if RussianPlural.prefersRussian {
            let unit = RussianPlural.form(count: days, one: "день", few: "дня", many: "дней")
            return "\(days) \(unit)"
        }
        return String(localized: "\(days) d")
    }
}

#Preview {
    DailyLessonCard(plan: DailyLessonPlan(
        title: "Today's lesson",
        subtitle: "8 words · 3 due · Mixed",
        words: [],
        minutes: 4,
        styleLabel: "Mixed",
        topicLabels: ["Travel"],
        canStart: true,
        isDone: false,
        correct: 0,
        total: 0,
        tomorrowWords: [],
        nextReviewCount: 0,
        nextReviewDate: nil
    ), onStart: {}, onListen: {})
        .padding()
        .environmentObject(ThemeStore())
}
