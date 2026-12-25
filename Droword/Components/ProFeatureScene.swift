import SwiftUI

struct ProFeatureScene: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme

    let feature: ProFeature
    var t: Double = 0
    var still: Bool = false
    var live: Bool = false

    private static let screenWidth: CGFloat = 393

    private struct Sample: Identifiable {
        let word: String
        let translation: String
        let type: String
        let transcription: String
        let example: String
        var id: String { word }
    }

    private static let suggestionSamples = [
        Sample(word: "La gare", translation: "Train station", type: "noun", transcription: "la ɡaʁ", example: "Le train part de la gare à midi."),
        Sample(word: "Le marché", translation: "Market", type: "noun", transcription: "lə maʁʃe", example: "On achète des fruits au marché."),
        Sample(word: "Voyager", translation: "To travel", type: "verb", transcription: "vwajaʒe", example: "J'aime voyager en été.")
    ]

    private static let scanSamples = [
        Sample(word: "Le billet", translation: "Ticket", type: "noun", transcription: "lə bijɛ", example: "J'ai perdu mon billet de train."),
        Sample(word: "Le quai", translation: "Platform", type: "noun", transcription: "lə kɛ", example: "Le train arrive au quai trois."),
        Sample(word: "Le retard", translation: "Delay", type: "noun", transcription: "lə ʁətaʁ", example: "Le train a dix minutes de retard.")
    ]

    var body: some View {
        switch feature {
        case .pathSteps: pathScene
        case .mistakeDrills: mistakesScene
        case .levelCheck: levelScene
        case .translations: translations
        case .voice: voice
        case .suggestions: suggestions
        case .stories: stories
        case .scans: scans
        case .themes: themes
        case .seasonal: seasonal
        case .icons: EmptyView()
        }
    }

    private static var pathSamples: [(title: String, kind: PathStep.Kind)] { [
        (String(localized: "Hello and goodbye"), .phrases),
        ("Le, la, les", .grammar),
        (String(localized: "Être and avoir"), .grammar),
        (String(localized: "Ordering at a café"), .listening),
        ("Passé composé", .grammar),
        (String(localized: "Asking the way"), .phrases),
        (String(localized: "Talk about your weekend"), .speaking)
    ] }

    private func pathHeader(_ done: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your path")
                .font(themeStore.display(32))
                .foregroundStyle(themeStore.mainText)
            Text(verbatim: "Français · A2")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.secondaryText)
            ProgressView(value: Double(done), total: 12)
                .tint(themeStore.mainAccentColor)
                .padding(.top, 6)
            Text("\(done) of \(12) steps")
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.secondaryText)
        }
        .padding(.top, 40)
    }

    private var pathScene: some View {
        let time = local(5)
        let advanced = still || time >= 2.2
        let done = advanced ? 4 : 3
        return VStack(alignment: .leading, spacing: 20) {
            pathHeader(done)
            VStack(spacing: 0) {
                ForEach(Array(Self.pathSamples.enumerated()), id: \.offset) { index, sample in
                    PathRoadRow(
                        number: index + 1,
                        title: sample.title,
                        kind: sample.kind,
                        done: index < done,
                        current: index == done
                    )
                    .overlay(alignment: .leading) {
                        if index == 3 {
                            touch(time, at: 1.5).offset(x: -12)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
    }

    private var mistakesScene: some View {
        let time = local(5)
        let fixed = !still && time >= 2.4
        return VStack(alignment: .leading, spacing: 20) {
            pathHeader(5)
            VStack(alignment: .leading, spacing: 10) {
                Text("Work on it")
                    .font(themeStore.semibold(20))
                    .foregroundStyle(themeStore.mainText)
                if !fixed {
                    WeakTopicRow(label: String(localized: "Articles"), fix: "le plage → la plage", count: 3)
                        .overlay { touch(time, at: 1.6) }
                        .transition(.opacity)
                }
                WeakTopicRow(label: "Passé composé", fix: "j'ai allé → je suis allé", count: 2)
                WeakTopicRow(label: String(localized: "Word order"), fix: "je aime → j'aime", count: 2)
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
    }

    private var levelScene: some View {
        let time = local(5)
        let levels = ["A1", "A2", "B1"]
        let shown = still ? 2 : min(2, Int(time / 1.2))
        return VStack(alignment: .leading, spacing: 20) {
            pathHeader(8)
            VStack(alignment: .leading, spacing: 12) {
                Text("Level check")
                    .font(themeStore.semibold(20))
                    .foregroundStyle(themeStore.mainText)
                Text(verbatim: levels[shown])
                    .font(themeStore.display(64))
                    .foregroundStyle(themeStore.mainAccentColor)
                    .frame(maxWidth: .infinity)
                Text(verbatim: levels.prefix(shown + 1).joined(separator: " → "))
                    .font(themeStore.medium(17))
                    .foregroundStyle(themeStore.mainText)
                    .frame(maxWidth: .infinity)
                Text("Check my level")
                    .duo3DStyle(themeStore.mainAccentColor)
                    .overlay { touch(time, at: 0.2) }
            }
            .padding(DesignSpacing.md)
            .cleanCard(themeStore: themeStore)
        }
        .padding(.horizontal, DesignSpacing.screenInset)
    }

    private func local(_ period: Double) -> Double {
        t.truncatingRemainder(dividingBy: period)
    }

    private func touch(_ time: Double, at start: Double) -> some View {
        let p = still ? 1 : MotionCurve.ramp(time, from: start, duration: 0.55)
        return Circle()
            .fill(themeStore.mainText.opacity(0.22))
            .frame(width: 56, height: 56)
            .scaleEffect(0.5 + 0.7 * p)
            .opacity(p > 0 && p < 1 ? sin(.pi * p) : 0)
    }

    private func waves(_ playing: Bool = false) -> some View {
        SoundWavesView(isPlaying: playing && live)
            .frame(width: 28, height: 28)
    }

    private func example(_ sentence: String, word: String) -> AttributedString {
        WordCardFace<EmptyView>.highlightedExample(sentence, word: word, forms: [], themeStore: themeStore)
    }

    private func sampleCard(_ sample: Sample, adding: Bool = false) -> some View {
        WordCardFace(
            word: sample.word,
            translation: sample.translation,
            type: sample.type,
            example: example(sample.example, word: sample.word),
            transcription: sample.transcription,
            isAdding: adding,
            onAdd: {},
            onSkip: {}
        ) {
            waves()
        }
    }

    private var homeHeader: some View {
        HStack(spacing: 16) {
            Circle()
                .fill(themeStore.secondaryText.opacity(0.15))
                .frame(width: 58, height: 58)
                .overlay(
                    Image(systemName: "person")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(themeStore.mainText.opacity(0.7))
                )
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    Text(verbatim: "Alex")
                        .font(themeStore.display(20))
                        .foregroundStyle(themeStore.mainText)
                        .tracking(-0.4)
                    MenuSymbol(systemName: "sparkle", color: themeStore.accentBlue, size: 16, weight: .medium, frameSize: 20)
                }
                Text("\(String(localized: "\(1) months")) with Droword")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
    }

    private var dictionaryChrome: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dictionary")
                .zoomerTitle(38)
                .padding(.top, DesignSpacing.titleTop)
                .padding(.horizontal, DesignSpacing.screenInset)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(themeStore.secondaryText)
                Text("Search words, translations, examples...")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 19)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isPixel ? themeStore.cardBg : themeStore.dividerColor.opacity(0.55))
            )
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 10)
    }

    private var translations: some View {
        let time = local(7.5)
        let stage: Int = {
            if still { return 4 }
            if time < 0.4 || time >= 6.9 { return -1 }
            return min(4, max(0, Int(floor((time - 0.9) / 0.5)) + 1))
        }()
        return VStack(spacing: 0) {
            dictionaryChrome
            VStack(spacing: 12) {
                if stage >= 0 {
                    WordCardFace(
                        word: "Bonjour",
                        translation: stage >= 2 ? "Hello" : nil,
                        type: stage >= 2 ? "interjection" : nil,
                        example: stage >= 3 ? example("Bonjour, je voudrais un café.", word: "Bonjour") : nil,
                        transcription: stage >= 1 ? "bɔ̃ʒuʁ" : nil,
                        explanation: stage >= 4 ? "A friendly greeting for any time of day." : nil,
                        tag: BuiltInTag.travel
                    ) {
                        waves()
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                WordCardFace(word: "Merci", translation: "Thank you", transcription: "mɛʁsi", isExpanded: false) {
                    waves()
                }
                WordCardFace(word: "Le fromage", translation: "Cheese", transcription: "lə fʁɔmaʒ", isExpanded: false) {
                    waves()
                }
            }
            .padding(.horizontal, DesignSpacing.screenInset)
            .padding(.top, 10)
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: stage)
        }
    }

    private var voice: some View {
        let time = local(4.2)
        let playing = !still && time > 0.45 && time < 2.8
        return VStack(spacing: 0) {
            dictionaryChrome
            VStack(spacing: 12) {
                WordCardFace(
                    word: "Bonjour",
                    translation: "Hello",
                    type: "interjection",
                    example: example("Bonjour, je voudrais un café.", word: "Bonjour"),
                    transcription: "bɔ̃ʒuʁ",
                    collocations: ["bonjour à tous", "dire bonjour"]
                ) {
                    waves(playing)
                }
                .overlay(alignment: .topTrailing) {
                    touch(time, at: 0.3)
                        .offset(x: -2, y: 2)
                }
                WordCardFace(word: "Merci", translation: "Thank you", transcription: "mɛʁsi", isExpanded: false) {
                    waves()
                }
            }
            .padding(.horizontal, DesignSpacing.screenInset)
            .padding(.top, 10)
        }
    }

    private var suggestions: some View {
        let time = local(6)
        let removed = !still && time >= 2.6 && time < 5.6
        let adding = !still && time >= 1.9 && time < 2.6
        let visible = removed ? Array(Self.suggestionSamples.dropFirst()) : Self.suggestionSamples
        return VStack(alignment: .leading, spacing: 0) {
            homeHeader
                .padding(.bottom, 16)
            VStack(alignment: .leading, spacing: 16) {
                Text("Suggestions")
                    .font(themeStore.display(24))
                    .foregroundStyle(themeStore.mainText)
                    .padding(.leading, 16)
                    .padding(.top, 8)
                VStack(spacing: 16) {
                    ForEach(visible) { sample in
                        let isFirst = sample.id == visible.first?.id && !removed
                        sampleCard(sample, adding: isFirst && adding)
                            .overlay(alignment: .bottomLeading) {
                                if isFirst {
                                    touch(time, at: 1.6)
                                        .offset(x: 23, y: -2)
                                }
                            }
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: removed)
        }
    }

    private var stories: some View {
        let time = local(6)
        let selected: String? = {
            if still { return "meadow" }
            if time >= 1.2 && time < 2.9 { return "meadow" }
            if time >= 2.9 && time < 5.6 { return "harbor" }
            return nil
        }()
        let glosses = ["meadow": "a grassy field", "harbor": "a place for boats"]
        return VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: "A morning walk")
                .font(themeStore.bold(24))
                .foregroundStyle(themeStore.mainText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, DesignSpacing.titleTop)
                .padding(.bottom, DesignSpacing.titleBottom)

            Text(storyText)
                .font(themeStore.regular(19))
                .foregroundStyle(themeStore.mainText)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Image(systemName: "character.book.closed")
                Text("Show translation")
            }
            .font(themeStore.medium(15))
            .foregroundStyle(themeStore.secondaryText)

            VStack(alignment: .leading, spacing: 6) {
                Text("Slipped into the story")
                    .font(themeStore.medium(15))
                    .foregroundStyle(themeStore.mainText)
                HStack(spacing: 8) {
                    ForEach(["meadow", "harbor"], id: \.self) { word in
                        Text(verbatim: word)
                            .font(themeStore.medium(14))
                            .foregroundStyle(Color("AccentGold"))
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .background(
                                Capsule().fill(Color("AccentGold").opacity(selected == word ? 0.28 : 0.14))
                            )
                            .overlay {
                                touch(time, at: word == "meadow" ? 0.95 : 2.65)
                            }
                    }
                }
            }
            .padding(.top, 4)

            if let selected {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: selected)
                            .font(themeStore.medium(16))
                            .foregroundStyle(themeStore.mainText)
                        Text(verbatim: glosses[selected] ?? "")
                            .font(themeStore.regular(14))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    waves()
                }
                .padding(14)
                .cleanCard(themeStore: themeStore, cornerRadius: themeStore.cardRadius)
                .id(selected)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .animation(.easeOut(duration: 0.25), value: selected)
    }

    private var storyText: AttributedString {
        HighlightedExample.makeStory(
            text: "Every morning Mia crossed the meadow behind her house. She waved at the fishermen in the harbor and smiled at the sea.",
            highlights: [("meadow", [], nil), ("harbor", [], nil)],
            baseColor: UIColor(themeStore.mainText),
            highlightColor: UIColor(Color("AccentGold")),
            baseFont: themeStore.uiFont(size: 19, weight: .regular),
            highlightFont: themeStore.uiFont(size: 19, weight: .bold)
        )
    }

    private var scans: some View {
        let time = local(8)
        let scanning = !still && time < 2.5
        return VStack(alignment: .leading, spacing: 24) {
            Text("Scan words")
                .sheetTitle()
                .padding(.top, DesignSpacing.titleTop)

            if scanning {
                scanPhoto(time)
                    .transition(.opacity)
            } else {
                scanResults(time)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .animation(.easeOut(duration: 0.3), value: scanning)
    }

    private func scanPhoto(_ time: Double) -> some View {
        let sweep = MotionCurve.easeInOut(MotionCurve.ramp(time, from: 0.2, duration: 1.8))
        let lineWidths: [CGFloat] = [0.9, 0.72, 0.84, 0.5, 0.8, 0.62, 0.76, 0.88, 0.56, 0.7, 0.82, 0.6]
        let marked: [Int: (CGFloat, CGFloat)] = [1: (0.12, 0.3), 5: (0.34, 0.26), 9: (0.08, 0.32)]
        let height: CGFloat = 420
        let inset: CGFloat = 22
        let spacing: CGFloat = 18
        let lineHeight: CGFloat = 10
        return VStack(spacing: 20) {
            GeometryReader { geo in
                let inner = geo.size.width - inset * 2
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .fill(themeStore.cardBg)
                    VStack(alignment: .leading, spacing: spacing) {
                        ForEach(Array(lineWidths.enumerated()), id: \.offset) { index, width in
                            let y = inset + CGFloat(index) * (spacing + lineHeight)
                            let passed = sweep * height > y + lineHeight
                            Capsule()
                                .fill(themeStore.mainText.opacity(0.12))
                                .frame(width: inner * width, height: lineHeight)
                                .overlay(alignment: .leading) {
                                    if let mark = marked[index] {
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(themeStore.mainAccentColor.opacity(passed ? 0.45 : 0))
                                            .frame(width: inner * mark.1, height: lineHeight + 10)
                                            .offset(x: inner * mark.0)
                                            .animation(.easeOut(duration: 0.25), value: passed)
                                    }
                                }
                        }
                    }
                    .padding(inset)

                    VStack(spacing: 0) {
                        LinearGradient(
                            colors: [themeStore.mainAccentColor.opacity(0), themeStore.mainAccentColor.opacity(0.35)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 44)
                        Rectangle()
                            .fill(themeStore.mainAccentColor)
                            .frame(height: 3)
                    }
                    .offset(y: -44 + sweep * (height - 3))
                    .opacity(1 - MotionCurve.ramp(time, from: 2.0, duration: 0.3))
                }
                .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .strokeBorder(themeStore.mainAccentColor.opacity(0.55), lineWidth: 2)
                )
            }
            .frame(height: height)

            Text("Extracting words from photo…")
                .font(themeStore.regular(15))
                .foregroundStyle(themeStore.secondaryText)
                .frame(maxWidth: .infinity)
        }
    }

    private func scanResults(_ time: Double) -> some View {
        let count = Self.scanSamples.count
        let addedAll = !still && time >= 4.9 && time < 7.6
        let shown = still ? count : min(count, max(0, Int(floor((time - 2.6) / 0.3)) + 1))
        let visible = addedAll ? 0 : shown
        return VStack(alignment: .leading, spacing: 24) {
            HStack {
                Text("\(count) words")
                    .font(themeStore.bold(20))
                    .foregroundStyle(themeStore.mainText)
                Spacer()
                if addedAll {
                    Text("\(count) added")
                        .font(themeStore.regular(13))
                        .foregroundStyle(themeStore.accentBlue)
                        .transition(.opacity)
                }
            }

            if addedAll {
                HStack(spacing: 10) {
                    Image(systemName: "camera")
                    Text("Scan another photo")
                }
                .duo3DSecondaryStyle()
                .transition(.opacity)
            } else {
                HStack(spacing: 6) {
                    AddPlusIcon()
                    Text("Add all")
                }
                .duo3DStyle(themeStore.mainAccentColor)
                .overlay {
                    touch(time, at: 4.5)
                }
                .transition(.opacity)
            }

            ForEach(Self.scanSamples.prefix(visible)) { sample in
                sampleCard(sample)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: visible)
        .animation(.easeOut(duration: 0.25), value: addedAll)
    }

    private func previewColors(_ palette: ThemeStore.Palette) -> ThemeStore.PreviewColors {
        ThemeStore.previewColors(
            for: palette,
            customHex: palette == .custom ? themeStore.customAccentHex : ThemeStore.defaultCustomAccentHex
        )
    }

    private var themes: some View {
        let palettes = ThemeStore.Palette.availableInPicker
        let period = 2.0
        let position: Double = {
            if still { return 0 }
            let step = floor(t / period)
            let slide = MotionCurve.easeInOut(MotionCurve.ramp(local(period), from: period - 0.55, duration: 0.55))
            return step + slide
        }()
        let frac = position - floor(position)
        let index = Int(floor(position)) % palettes.count
        let next = (index + 1) % palettes.count
        let current = frac < 0.5 ? index : next
        let palette = palettes[current]
        return VStack(spacing: 0) {
            HStack {
                CloseButtonIcon()
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 44)

            VStack(spacing: 0) {
                Text("App background")
                    .sheetTitle()
                Text(palette.title)
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }
            .padding(.bottom, 12)

            ZStack(alignment: .top) {
                themePage(palettes[index])
                    .offset(x: -frac * Self.screenWidth)
                themePage(palettes[next])
                    .offset(x: (1 - frac) * Self.screenWidth)
            }
            .frame(width: Self.screenWidth, alignment: .top)
            .clipped()

            PageCapsules(
                count: palettes.count,
                selection: current,
                activeColor: previewColors(palette).mainAccentColor,
                glass: palette == .glass,
                usesThemeGlass: false
            )
            .padding(.top, 4)

            Text("Choose")
                .modifier(ThemeChooseChrome(
                    accent: previewColors(palette).mainAccentColor,
                    isCurrent: false,
                    useDuoChrome: palette == .duolingo,
                    usePixelChrome: palette == .pixel,
                    useGlass: palette == .glass,
                    labelColor: colorScheme == .dark ? .white : .black
                ))
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 16)
        }
    }

    private func themePage(_ palette: ThemeStore.Palette) -> some View {
        ThemePreviewCard(palette: palette, colors: previewColors(palette))
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .frame(width: Self.screenWidth)
    }

    private var seasonal: some View {
        let seasons = Season.allCases
        let season = still ? Season.current : seasons[Int(t / 3.5) % seasons.count]
        let plan = DailyLessonPlan(
            title: String(localized: "Today's lesson"),
            subtitle: "",
            words: [],
            minutes: 4,
            styleLabel: "",
            topicLabels: [BuiltInTag.displayName(BuiltInTag.travel)],
            canStart: true,
            isDone: false,
            correct: 0,
            total: 0,
            tomorrowWords: [],
            nextReviewCount: 0,
            nextReviewDate: nil
        )
        return ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 24) {
                homeHeader
                    .padding(.bottom, 16)
                DailyLessonCard(plan: plan, onStart: {})
                    .padding(.horizontal, 20)
                VStack(alignment: .leading, spacing: 16) {
                    Text("Suggestions")
                        .font(themeStore.display(24))
                        .foregroundStyle(themeStore.mainText)
                        .padding(.leading, 16)
                    sampleCard(Self.suggestionSamples[2])
                }
                .padding(.horizontal, 20)
            }
            SeasonalOverlayView(animated: live, seasonOverride: season)
                .id(season)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.6), value: season)
    }
}

#Preview {
    ProFeatureScene(feature: .suggestions, t: 3)
        .environmentObject(ThemeStore())
        .frame(width: 393, height: 800, alignment: .top)
}
