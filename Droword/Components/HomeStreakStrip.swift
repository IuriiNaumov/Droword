import SwiftUI

struct HomeStreakStrip: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @ObservedObject private var activity = StudyActivityStore.shared

    var onOpenCalendar: (() -> Void)? = nil
    var celebrateToday: Bool = false
    var celebrationDelay: Duration = .milliseconds(600)
    var onCelebrated: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var todayFill: CGFloat = 1
    @State private var checkScale: CGFloat = 1
    @State private var todayBounce: CGFloat = 1
    @State private var burst = 0
    @State private var celebrating = false
    @State private var celebrationTask: Task<Void, Never>?

    private var days: [Date] { WeekProgress.weekDays() }

    private var addedDays: Set<Date> { WeekProgress.addedDays(store.words) }

    private func isActive(_ day: Date, added: Set<Date>) -> Bool {
        WeekProgress.isActive(day, studied: activity.studied(on: day), addedDays: added)
    }

    private var studiedThisWeek: Int {
        let added = addedDays
        return days.filter { isActive($0, added: added) }.count
    }

    private var knownCount: Int {
        WordMastery.knownCount(in: store.words, language: languageStore.learningLanguage)
    }

    private var knownGain: Int {
        let known = knownCount
        return max(0, known - WeekProgress.knownBaseline(currentKnown: known, language: languageStore.learningLanguage))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text("Your week")
                    .font(themeStore.bold(16))
                    .foregroundStyle(themeStore.mainText)
                Spacer(minLength: 8)
                goalChip
            }

            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    let studied = isActive(day, added: addedDays)
                    let isToday = Calendar.current.isDateInToday(day)
                    let isFuture = day > Date() && !isToday
                    let fill: CGFloat = isToday ? todayFill : 1
                    VStack(spacing: 6) {
                        Circle()
                            .fill(themeStore.mainAccentColor.opacity(isToday ? 0.18 : 0.08))
                            .frame(width: 30, height: 30)
                            .overlay {
                                if isToday, !studied || fill < 1 {
                                    Circle()
                                        .strokeBorder(themeStore.mainAccentColor, lineWidth: 2)
                                }
                            }
                            .overlay {
                                if studied {
                                    Circle()
                                        .fill(themeStore.mainAccentColor)
                                        .scaleEffect(fill)
                                        .opacity(fill > 0 ? 1 : 0)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .scaleEffect(isToday ? checkScale : 1)
                                }
                            }
                            .scaleEffect(isToday ? todayBounce : 1)
                            .background {
                                if isToday {
                                    StarBurst(trigger: burst, radius: 34, starSize: 12, ringColor: themeStore.mainAccentColor)
                                }
                            }
                        Text(Self.weekday(day))
                            .font(isToday ? themeStore.bold(11) : themeStore.regular(11))
                            .foregroundStyle(isToday ? themeStore.mainAccentColor : themeStore.secondaryText)
                    }
                    .opacity(isFuture ? 0.45 : 1)
                    .frame(maxWidth: .infinity)
                }
            }

            if knownCount > 0 {
                Rectangle()
                    .fill(themeStore.dividerColor.opacity(0.7))
                    .frame(height: 1)

                HStack(spacing: 8) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(themeStore.mainText)
                    Text(knownLine)
                        .font(themeStore.semibold(15))
                        .foregroundStyle(themeStore.mainText)
                    Spacer(minLength: 8)
                    if knownGain > 0 {
                        Text("+\(knownGain) this week")
                            .font(themeStore.bold(12))
                            .foregroundStyle(themeStore.accentGreen)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(themeStore.accentGreen.opacity(0.14)))
                    }
                }
                .accessibilityElement(children: .combine)

                if let step = LevelGoal.next(after: knownCount, above: languageStore.learningLevel) {
                    VStack(alignment: .leading, spacing: 6) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(themeStore.mainAccentColor.opacity(0.12))
                                Capsule()
                                    .fill(themeStore.mainAccentColor)
                                    .frame(width: max(6, geo.size.width * step.progress(known: knownCount)))
                            }
                        }
                        .frame(height: 6)

                        HStack {
                            Text("Next level: \(step.level)")
                            Spacer(minLength: 8)
                            Text(verbatim: "\(knownCount) / \(step.target)")
                        }
                        .font(themeStore.regular(12))
                        .foregroundStyle(themeStore.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .onTapGesture { onOpenCalendar?() }
        .onAppear {
            activity.ensureMigrated(from: store.words)
        }
        .onChange(of: celebrateToday && isActive(Date(), added: addedDays), initial: true) { _, ready in
            if ready {
                playTodayFill()
            } else if celebrating {
                celebrationTask?.cancel()
            }
        }
    }

    private var knownLine: String {
        String(localized: "You know \(knownCount) words")
    }

    private var goalChip: some View {
        let reached = studiedThisWeek >= WeekProgress.goalDays
        return HStack(spacing: 4) {
            if reached {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .heavy))
            }
            Text(reached
                 ? String(localized: "Goal reached")
                 : String(localized: "Goal \(min(studiedThisWeek, WeekProgress.goalDays))/\(WeekProgress.goalDays)"))
                .font(themeStore.bold(12))
        }
        .foregroundStyle(reached ? Color.white : themeStore.mainAccentColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(reached ? themeStore.mainAccentColor : themeStore.mainAccentColor.opacity(0.14))
        )
        .accessibilityElement(children: .combine)
    }

    private func playTodayFill() {
        guard !celebrating else { return }
        celebrating = true
        guard !reduceMotion else {
            Haptics.success()
            celebrating = false
            onCelebrated?()
            return
        }
        todayFill = 0
        checkScale = 0
        celebrationTask = Task { @MainActor in
            try? await Task.sleep(for: celebrationDelay)
            guard !Task.isCancelled else {
                todayFill = 1
                checkScale = 1
                celebrating = false
                return
            }
            Haptics.dayFilled()
            withAnimation(.easeIn(duration: 0.26)) { todayBounce = 0.82 }
            withAnimation(.spring(response: 0.36, dampingFraction: 0.55).delay(0.04)) { todayFill = 1 }
            try? await Task.sleep(for: .milliseconds(280))
            burst += 1
            withAnimation(.spring(response: 0.3, dampingFraction: 0.4)) {
                todayBounce = 1.25
                checkScale = 1.3
            }
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                todayBounce = 1
                checkScale = 1
            }
            celebrating = false
            onCelebrated?()
        }
    }

    private static func weekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.locale
        formatter.dateFormat = "EEEEE"
        return formatter.string(from: date)
    }
}

#Preview {
    HomeStreakStrip()
        .padding()
        .environmentObject(WordsStore())
        .environmentObject(ThemeStore())
        .environmentObject(LanguageStore())
}
