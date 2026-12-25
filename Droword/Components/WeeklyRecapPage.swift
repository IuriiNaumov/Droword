import SwiftUI

struct WeeklyRecap: Equatable {
    let daysStudied: Int
    let wordsAdded: Int
    let wordsLearned: Int
    let knownTotal: Int
    let hardestWord: String?

    static func make(words: [StoredWord], language: String, now: Date = Date()) -> WeeklyRecap {
        let days = WeekProgress.weekDays(containing: now)
        let start = days.first ?? Calendar.current.startOfDay(for: now)
        let studied = WeekProgress.studiedDays(in: days.filter { $0 <= now }, activity: .shared)
        let languageWords = words.filter { $0.fromLanguage == language }
        let added = languageWords.filter { $0.dateAdded >= start }.count
        let known = WordMastery.knownCount(in: words, language: language)
        let baseline = WeekProgress.knownBaseline(currentKnown: known, language: language, now: now)
        let hardest = languageWords
            .filter { $0.introduced && $0.lapses > 0 }
            .max { $0.lapses < $1.lapses }?
            .word
        return WeeklyRecap(
            daysStudied: studied,
            wordsAdded: added,
            wordsLearned: max(0, known - baseline),
            knownTotal: known,
            hardestWord: hardest
        )
    }

    static func isDue(seenWeek: String, now: Date = Date()) -> Bool {
        let cal = Calendar.current
        guard let last = WeekProgress.weekDays(containing: now).last, cal.isDate(last, inSameDayAs: now) else { return false }
        return seenWeek != WeekProgress.weekKey(for: now)
    }
}

struct WeeklyRecapPage: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    let recap: WeeklyRecap
    let onClose: () -> Void

    @State private var iconScale: CGFloat = 0.72
    @State private var textOpacity: Double = 0
    @State private var tilesVisible = false
    @State private var footerOpacity: Double = 0
    @State private var shareImage: Image?

    var body: some View {
        ZStack {
            themeStore.appBg.ignoresSafeArea()

            SoftCoverScrollCentered(footerHeight: 140) {
                VStack(spacing: 0) {
                    SoftCoverHero(
                        systemName: "chart.line.uptrend.xyaxis",
                        color: themeStore.iconAccent,
                        iconScale: iconScale
                    )

                    VStack(spacing: 8) {
                        Text("Your week in words")
                            .font(themeStore.display(32))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)
                            .multilineTextAlignment(.center)

                        Text(subtitle)
                            .font(themeStore.regular(16))
                            .foregroundStyle(themeStore.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 18)
                    .opacity(textOpacity)

                    WeeklyRecapStats(recap: recap)
                        .padding(.top, 28)
                        .opacity(tilesVisible ? 1 : 0)
                        .offset(y: tilesVisible ? 0 : 14)
                }
            } footer: {
                VStack(spacing: DesignSpacing.buttonGap) {
                    if let shareImage {
                        ShareLink(
                            item: shareImage,
                            preview: SharePreview(String(localized: "My week in Droword"), image: shareImage)
                        ) {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 15, weight: .bold))
                                Text("Share my week")
                            }
                            .duo3DStyle(themeStore.mainAccentColor)
                        }
                        .buttonStyle(Duo3DButtonStyle())
                    }

                    Button {
                        Haptics.softTap()
                        onClose()
                    } label: {
                        Text("Close")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
                .opacity(footerOpacity)
            }
        }
        .onAppear {
            renderShareImage()
            play()
        }
    }

    private var subtitle: String {
        if recap.wordsLearned > 0 {
            return String(localized: "You now know \(recap.knownTotal) words. That's real progress.")
        }
        return String(localized: "Every day you showed up counts. Next week, let's lock in a few more words.")
    }

    private func renderShareImage() {
        let card = WeeklyRecapShareCard(recap: recap)
            .environmentObject(themeStore)
            .environment(\.stickerStyle, themeStore.stickerStyle)
        let renderer = ImageRenderer(content: card)
        renderer.scale = max(displayScale, 3)
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }

    private func play() {
        Haptics.encourage()
        guard !reduceMotion else {
            iconScale = 1
            textOpacity = 1
            tilesVisible = true
            footerOpacity = 1
            return
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) { iconScale = 1 }
        withAnimation(.easeOut(duration: 0.35).delay(0.12)) { textOpacity = 1 }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82).delay(0.25)) { tilesVisible = true }
        withAnimation(.easeOut(duration: 0.3).delay(0.55)) { footerOpacity = 1 }
    }
}

private struct WeeklyRecapStats: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let recap: WeeklyRecap

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                tile(value: "\(recap.daysStudied)/7", label: String(localized: "Days"))
                tile(value: "\(recap.wordsAdded)", label: String(localized: "Added"))
                tile(value: "+\(recap.wordsLearned)", label: String(localized: "Learned"))
            }

            if let hardest = recap.hardestWord {
                HStack(spacing: 12) {
                    StickerSymbol(systemName: "dumbbell", size: 28, color: themeStore.mainAccentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Toughest word")
                            .font(themeStore.regular(13))
                            .foregroundStyle(themeStore.secondaryText)
                        Text(hardest.displayCapitalized)
                            .font(themeStore.semibold(16))
                            .foregroundStyle(themeStore.mainText)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .fill(themeStore.cardBg)
                )
            }
        }
    }

    private func tile(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(themeStore.bold(24))
                .foregroundStyle(themeStore.mainText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(themeStore.regular(13))
                .foregroundStyle(themeStore.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.cardBg)
        )
    }
}

private struct WeeklyRecapShareCard: View {
    @EnvironmentObject private var themeStore: ThemeStore
    let recap: WeeklyRecap

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("My week in words")
                .font(themeStore.display(30))
                .foregroundStyle(themeStore.mainText)
            Text("I know \(recap.knownTotal) words now")
                .font(themeStore.medium(17))
                .foregroundStyle(themeStore.secondaryText)
            WeeklyRecapStats(recap: recap)
            Text("Saved in Droword")
                .font(themeStore.semibold(14))
                .foregroundStyle(themeStore.mainAccentColor)
        }
        .padding(28)
        .frame(width: 360)
        .background(themeStore.appBg)
    }
}

#Preview {
    WeeklyRecapPage(
        recap: WeeklyRecap(daysStudied: 5, wordsAdded: 18, wordsLearned: 12, knownTotal: 86, hardestWord: "la orilla"),
        onClose: {}
    )
    .environmentObject(ThemeStore())
}
