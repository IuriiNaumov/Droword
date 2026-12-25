import WidgetKit
import SwiftUI

private struct WidgetWord: Codable {
    let word: String
    let translation: String?
    let dueDate: Date?
    let dateAdded: Date
    let introduced: Bool
    let fromLanguage: String?

    private enum CodingKeys: String, CodingKey {
        case word, translation, dueDate, dateAdded, introduced, fromLanguage
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        word = try c.decode(String.self, forKey: .word)
        translation = try c.decodeIfPresent(String.self, forKey: .translation)
        dueDate = try c.decodeIfPresent(Date.self, forKey: .dueDate)
        dateAdded = (try? c.decode(Date.self, forKey: .dateAdded)) ?? Date()
        introduced = (try? c.decodeIfPresent(Bool.self, forKey: .introduced)) ?? (dueDate != nil)
        fromLanguage = try c.decodeIfPresent(String.self, forKey: .fromLanguage)
    }

    var hasTranslation: Bool {
        !(translation?.isEmpty ?? true)
    }
}

private enum WidgetData {
    static let appGroupID = "group.com.droword.shared"
    static let storageKey = "WordsStore.words"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }

    static func words() -> [WidgetWord] {
        guard let defaults,
              let data = defaults.data(forKey: storageKey),
              let words = try? JSONDecoder().decode([WidgetWord].self, from: data) else {
            return []
        }
        guard let language = defaults.string(forKey: "learningLanguage"), !language.isEmpty else {
            return words
        }
        return words.filter { $0.fromLanguage == nil || $0.fromLanguage == language }
    }
}

private enum WidgetStyle {
    static let success = Color(widgetHex: "#22B15F")

    static func accent(for scheme: ColorScheme) -> Color {
        let key = scheme == .dark ? "widget.accentDark" : "widget.accentLight"
        let fallback = scheme == .dark ? "#8B6FFF" : "#7A5AF8"
        return Color(widgetHex: WidgetData.defaults?.string(forKey: key) ?? fallback)
    }

    static func background(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(widgetHex: "#15141C") : Color(widgetHex: "#F5F4FA")
    }

    static func card(for scheme: ColorScheme, mode: WidgetRenderingMode) -> Color {
        if mode == .accented { return Color.primary.opacity(0.12) }
        return scheme == .dark ? Color(widgetHex: "#23212E") : .white
    }
}

private extension Color {
    init(widgetHex: String) {
        let clean = widgetHex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        let rgb = UInt64(clean, radix: 16) ?? 0
        self = Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

private extension Font {
    enum OnestWeight: String {
        case medium = "Onest-Medium"
        case semibold = "Onest-SemiBold"
        case bold = "Onest-Bold"
        case extraBold = "Onest-ExtraBold"
    }

    static func onest(_ weight: OnestWeight, _ size: CGFloat) -> Font {
        .custom(weight.rawValue, fixedSize: size)
    }
}

private struct WidgetBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if renderingMode == .accented {
            Color.clear
        } else {
            WidgetStyle.background(for: colorScheme)
        }
    }
}

private struct WidgetMark: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    let systemName: String
    var tint: Color? = nil
    var size: CGFloat = 40

    var body: some View {
        let isAccented = renderingMode == .accented
        let fill = tint ?? WidgetStyle.accent(for: colorScheme)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(isAccented ? Color.primary.opacity(0.2) : fill)
                .widgetAccentable()
            Image(systemName: systemName)
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundStyle(isAccented ? Color.primary : Color.white)
        }
        .frame(width: size, height: size)
    }
}

private struct WidgetChip: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    let systemName: String
    let title: LocalizedStringKey

    var body: some View {
        let isAccented = renderingMode == .accented
        HStack(spacing: 5) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .bold))
            Text(title)
                .font(.onest(.bold, 13))
        }
        .foregroundStyle(isAccented ? Color.primary : Color.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(isAccented ? Color.primary.opacity(0.2) : WidgetStyle.accent(for: colorScheme))
        )
        .widgetAccentable()
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let dueCount: Int
    let totalWords: Int
    let featuredWord: String?
    let featuredTranslation: String?
    let lessonDone: Bool
    let lessonScore: String?

    var isDone: Bool { lessonDone && dueCount == 0 }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(
            date: Date(),
            dueCount: 3,
            totalWords: 12,
            featuredWord: "serendipity",
            featuredTranslation: "счастливая случайность",
            lessonDone: false,
            lessonScore: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
        completion(buildEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        let entry = buildEntry()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func buildEntry() -> SimpleEntry {
        let words = WidgetData.words()
        let now = Date()
        let dueWords = words.filter { word in
            guard word.introduced, let due = word.dueDate else { return false }
            return due <= now
        }
        let picked = Self.pickWordOfTheDay(dueWords: dueWords, allWords: words)

        let today: String = {
            let df = DateFormatter()
            df.calendar = Calendar(identifier: .gregorian)
            df.dateFormat = "yyyy-MM-dd"
            return df.string(from: now)
        }()
        let defaults = WidgetData.defaults
        let lessonDone = (defaults?.string(forKey: "widget.lessonDay") ?? "") == today
        let lessonTotal = defaults?.integer(forKey: "widget.lessonTotal") ?? 0
        let lessonCorrect = defaults?.integer(forKey: "widget.lessonCorrect") ?? 0
        let lessonScore = lessonDone && lessonTotal > 0 ? "\(lessonCorrect)/\(lessonTotal)" : nil

        return SimpleEntry(
            date: now,
            dueCount: dueWords.count,
            totalWords: words.count,
            featuredWord: picked?.word,
            featuredTranslation: picked?.translation,
            lessonDone: lessonDone,
            lessonScore: lessonScore
        )
    }

    private static func pickWordOfTheDay(dueWords: [WidgetWord], allWords: [WidgetWord]) -> WidgetWord? {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        let pools = [
            dueWords.filter(\.hasTranslation),
            allWords.filter(\.hasTranslation),
            allWords
        ]
        guard let pool = pools.first(where: { !$0.isEmpty }) else { return nil }
        return pool[dayOfYear % pool.count]
    }
}

struct DrowordWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entry.isDone {
                WidgetMark(systemName: "checkmark", tint: WidgetStyle.success, size: 40)
            } else {
                WidgetMark(systemName: entry.totalWords == 0 ? "plus" : "bolt.fill", size: 40)
            }

            Spacer(minLength: 8)

            Text(headline)
                .font(.onest(.bold, 18))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .widgetAccentable()

            subline
                .font(.onest(.medium, 13))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(16)
    }

    private var headline: LocalizedStringKey {
        if entry.totalWords == 0 { return "Add a word" }
        if entry.isDone { return "Done for today" }
        return "Today's lesson"
    }

    private var subline: Text {
        if entry.totalWords == 0 { return Text("Your first lesson starts here") }
        if entry.isDone {
            if let score = entry.lessonScore { return Text("\(score) correct") }
            return Text("See you tomorrow")
        }
        if entry.dueCount > 0 { return Text("\(entry.dueCount) to review") }
        if let word = entry.featuredWord { return Text(verbatim: word) }
        return Text("Ready when you are")
    }
}

struct DrowordMediumWidgetView: View {
    var entry: Provider.Entry
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                status

                Spacer(minLength: 6)

                if entry.totalWords == 0 {
                    WidgetChip(systemName: "plus", title: "Add a word")
                } else if !entry.isDone {
                    WidgetChip(systemName: "bolt.fill", title: "Start lesson")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
                .padding(.vertical, 4)
                .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 4) {
                Text("Word of the day")
                    .font(.onest(.semibold, 12))
                    .foregroundStyle(.secondary)

                if let word = entry.featuredWord {
                    Text(verbatim: word)
                        .font(.onest(.extraBold, 22))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .widgetAccentable()

                    if let translation = entry.featuredTranslation, !translation.isEmpty {
                        Text(verbatim: translation)
                            .font(.onest(.medium, 14))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                } else {
                    Text("Add your first word")
                        .font(.onest(.semibold, 16))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(16)
    }

    @ViewBuilder
    private var status: some View {
        if entry.isDone {
            WidgetMark(systemName: "checkmark", tint: WidgetStyle.success, size: 36)
                .padding(.bottom, 6)
            Text("Done for today")
                .font(.onest(.bold, 17))
                .foregroundStyle(.primary)
                .widgetAccentable()
            if let score = entry.lessonScore {
                Text("\(score) correct")
                    .font(.onest(.medium, 13))
                    .foregroundStyle(.secondary)
            }
        } else if entry.dueCount > 0 {
            Text(verbatim: "\(entry.dueCount)")
                .font(.onest(.extraBold, 40))
                .foregroundStyle(renderingMode == .accented ? Color.primary : WidgetStyle.accent(for: colorScheme))
                .widgetAccentable()
                .contentTransition(.numericText())
            Text("to review")
                .font(.onest(.medium, 13))
                .foregroundStyle(.secondary)
        } else {
            WidgetMark(systemName: entry.totalWords == 0 ? "plus" : "bolt.fill", size: 36)
                .padding(.bottom, 6)
            Text(entry.totalWords == 0 ? "Add a word" : "Today's lesson")
                .font(.onest(.bold, 17))
                .foregroundStyle(.primary)
                .widgetAccentable()
            Text(entry.totalWords == 0 ? "Your first lesson starts here" : "Ready when you are")
                .font(.onest(.medium, 13))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}

struct DrowordRectangularWidgetView: View {
    var entry: Provider.Entry

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                AccessoryWidgetBackground()
                    .clipShape(Circle())
                if entry.isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                } else if entry.dueCount > 0 {
                    Text(verbatim: "\(entry.dueCount)")
                        .font(.onest(.extraBold, 15))
                } else {
                    Image(systemName: entry.totalWords > 0 ? "bolt.fill" : "plus")
                        .font(.system(size: 14, weight: .bold))
                }
            }
            .frame(width: 32, height: 32)
            .widgetAccentable()

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.onest(.bold, 15))
                    .lineLimit(1)
                    .widgetAccentable()
                subtitle
                    .font(.onest(.medium, 12))
                    .lineLimit(1)
                    .opacity(0.75)
            }
            Spacer(minLength: 0)
        }
    }

    private var title: LocalizedStringKey {
        if entry.totalWords == 0 { return "Add a word" }
        if entry.isDone { return "Done for today" }
        return "Today's lesson"
    }

    private var subtitle: Text {
        if entry.isDone, let score = entry.lessonScore { return Text("\(score) correct") }
        if entry.dueCount > 0 { return Text("\(entry.dueCount) to review") }
        if entry.totalWords == 0 { return Text("Your first lesson starts here") }
        return Text("Ready when you are")
    }
}

struct DrowordAdaptiveWidgetView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            DrowordRectangularWidgetView(entry: entry)
        case .systemMedium:
            DrowordMediumWidgetView(entry: entry)
        default:
            DrowordWidgetEntryView(entry: entry)
        }
    }
}

struct Droword_Widget: Widget {
    let kind: String = "AddWordWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DrowordAdaptiveWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetBackground()
                }
                .widgetURL(URL(string: entry.totalWords == 0 ? "droword://add" : "droword://open"))
        }
        .configurationDisplayName(Text("Today's lesson"))
        .description(Text("Lesson status and a word of the day"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

struct AddWordQuickEntry: TimelineEntry {
    let date: Date
}

struct AddWordQuickProvider: TimelineProvider {
    func placeholder(in context: Context) -> AddWordQuickEntry {
        AddWordQuickEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (AddWordQuickEntry) -> Void) {
        completion(AddWordQuickEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AddWordQuickEntry>) -> Void) {
        completion(Timeline(entries: [AddWordQuickEntry(date: Date())], policy: .never))
    }
}

struct AddWordQuickWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .widgetAccentable()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .systemMedium:
                HStack(spacing: 10) {
                    Link(destination: URL(string: "droword://add")!) {
                        actionTile(systemName: "plus", title: "Add a word", hint: "Type it in")
                    }
                    Link(destination: URL(string: "droword://scan")!) {
                        actionTile(systemName: "doc.text.viewfinder", title: "Scan a page", hint: "Words from a photo")
                    }
                }
                .padding(12)
            default:
                VStack(spacing: 10) {
                    WidgetMark(systemName: "plus", size: 64)
                    Text("Add a word")
                        .font(.onest(.bold, 15))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular {
                AccessoryWidgetBackground()
            } else {
                WidgetBackground()
            }
        }
    }

    private func actionTile(systemName: String, title: LocalizedStringKey, hint: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetMark(systemName: systemName, size: 40)
            Spacer(minLength: 6)
            Text(title)
                .font(.onest(.bold, 16))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .widgetAccentable()
            Text(hint)
                .font(.onest(.medium, 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(WidgetStyle.card(for: colorScheme, mode: renderingMode))
        )
    }
}

struct AddWordQuickWidget: Widget {
    let kind: String = "AddWordQuickWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AddWordQuickProvider()) { _ in
            AddWordQuickWidgetView()
                .widgetURL(URL(string: "droword://add"))
        }
        .configurationDisplayName(Text("Add a new word"))
        .description(Text("Add a word or scan a page in one tap"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

struct RecentWordsEntry: TimelineEntry {
    let date: Date
    let words: [(word: String, translation: String?)]
}

struct RecentWordsProvider: TimelineProvider {
    func placeholder(in context: Context) -> RecentWordsEntry {
        RecentWordsEntry(date: Date(), words: [
            ("bonjour", "hello"),
            ("merci", "thanks"),
            ("salut", "hi")
        ])
    }

    func getSnapshot(in context: Context, completion: @escaping (RecentWordsEntry) -> Void) {
        completion(buildEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RecentWordsEntry>) -> Void) {
        let entry = buildEntry()
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func buildEntry() -> RecentWordsEntry {
        let recent = WidgetData.words()
            .sorted { $0.dateAdded > $1.dateAdded }
            .prefix(3)
            .map { (word: $0.word, translation: $0.translation) }
        return RecentWordsEntry(date: Date(), words: Array(recent))
    }
}

struct RecentWordsWidgetView: View {
    var entry: RecentWordsEntry
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.widgetFamily) private var family

    private var isMedium: Bool { family == .systemMedium }

    private var cardFill: Color {
        WidgetStyle.card(for: colorScheme, mode: renderingMode)
    }

    var body: some View {
        Group {
            if entry.words.isEmpty {
                emptyState
            } else if isMedium {
                mediumCards
            } else {
                smallCards
            }
        }
        .padding(isMedium ? 14 : 12)
        .containerBackground(for: .widget) {
            WidgetBackground()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            WidgetMark(systemName: "plus", size: 44)
            Text("No words yet")
                .font(.onest(.bold, 15))
                .foregroundStyle(.primary)
            Text("Tap to add your first")
                .font(.onest(.medium, 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var smallCards: some View {
        VStack(spacing: 6) {
            ForEach(Array(entry.words.enumerated()), id: \.offset) { _, item in
                wordCard(item, compact: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var mediumCards: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(entry.words.enumerated()), id: \.offset) { _, item in
                wordCard(item, compact: false)
            }
            if entry.words.count < 3 {
                ForEach(0..<(3 - entry.words.count), id: \.self) { _ in
                    Color.clear
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func wordCard(
        _ item: (word: String, translation: String?),
        compact: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: compact ? 1 : 4) {
            Text(verbatim: item.word)
                .font(.onest(.bold, compact ? 14 : 16))
                .foregroundStyle(.primary)
                .lineLimit(compact ? 1 : 2)
                .minimumScaleFactor(0.8)
                .widgetAccentable()

            if let translation = item.translation, !translation.isEmpty {
                Text(verbatim: translation)
                    .font(.onest(.medium, compact ? 11 : 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(compact ? 1 : 3)
                    .minimumScaleFactor(0.85)
            }

            if !compact {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity, alignment: .topLeading)
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 7 : 12)
        .background(
            RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous)
                .fill(cardFill)
        )
    }
}

struct RecentWordsWidget: Widget {
    let kind: String = "RecentWordsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RecentWordsProvider()) { entry in
            RecentWordsWidgetView(entry: entry)
                .widgetURL(URL(string: entry.words.isEmpty ? "droword://add" : "droword://dictionary"))
        }
        .configurationDisplayName("Recent words")
        .description("Last three words as dictionary cards")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

#Preview(as: .systemSmall) {
    Droword_Widget()
} timeline: {
    SimpleEntry(date: .now, dueCount: 5, totalWords: 42,
                featuredWord: "serendipity", featuredTranslation: "счастливая случайность",
                lessonDone: false, lessonScore: nil)
    SimpleEntry(date: .now, dueCount: 0, totalWords: 42,
                featuredWord: "ephemeral", featuredTranslation: "мимолётный",
                lessonDone: true, lessonScore: "7/8")
    SimpleEntry(date: .now, dueCount: 0, totalWords: 0,
                featuredWord: nil, featuredTranslation: nil,
                lessonDone: false, lessonScore: nil)
}

#Preview(as: .systemMedium) {
    Droword_Widget()
} timeline: {
    SimpleEntry(date: .now, dueCount: 5, totalWords: 42,
                featuredWord: "serendipity", featuredTranslation: "счастливая случайность",
                lessonDone: false, lessonScore: nil)
    SimpleEntry(date: .now, dueCount: 0, totalWords: 42,
                featuredWord: "ephemeral", featuredTranslation: "мимолётный",
                lessonDone: true, lessonScore: "7/8")
}

#Preview("Add small", as: .systemSmall) {
    AddWordQuickWidget()
} timeline: {
    AddWordQuickEntry(date: .now)
}

#Preview("Add medium", as: .systemMedium) {
    AddWordQuickWidget()
} timeline: {
    AddWordQuickEntry(date: .now)
}

#Preview(as: .accessoryCircular) {
    AddWordQuickWidget()
} timeline: {
    AddWordQuickEntry(date: .now)
}

#Preview(as: .accessoryRectangular) {
    Droword_Widget()
} timeline: {
    SimpleEntry(date: .now, dueCount: 5, totalWords: 42,
                featuredWord: nil, featuredTranslation: nil,
                lessonDone: false, lessonScore: nil)
}

#Preview("Recent small", as: .systemSmall) {
    RecentWordsWidget()
} timeline: {
    RecentWordsEntry(date: .now, words: [
        ("bonjour", "hello"),
        ("merci", "thanks"),
        ("salut", "hi")
    ])
    RecentWordsEntry(date: .now, words: [])
}

#Preview("Recent medium", as: .systemMedium) {
    RecentWordsWidget()
} timeline: {
    RecentWordsEntry(date: .now, words: [
        ("bonjour", "hello"),
        ("merci", "thanks"),
        ("serendipity", "счастливая случайность")
    ])
}
