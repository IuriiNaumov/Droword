import WidgetKit
import SwiftUI
import AppIntents

private struct ReviewWidgetWord: Codable {
    let id: UUID?
    let word: String
    let transcription: String?
    let translation: String?
    let dueDate: Date?
    let introduced: Bool?
    let fromLanguage: String?
}

private enum ReviewWidgetData {
    static let appGroupID = "group.com.droword.shared"
    static let wordsKey = "WordsStore.words"
    static let inboxKey = "reviewInbox.pending"
    static let revealedKey = "widget.review.revealedID"
    static let doneTodayKey = "widget.review.doneToday"

    struct InboxEntry: Codable {
        let id: UUID
        let remembered: Bool
        let date: Date
    }

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }

    static func inbox() -> [InboxEntry] {
        guard let data = defaults?.data(forKey: inboxKey),
              let entries = try? JSONDecoder().decode([InboxEntry].self, from: data) else { return [] }
        return entries
    }

    static func appendGrade(id: UUID, remembered: Bool) {
        var entries = inbox()
        entries.removeAll { $0.id == id }
        entries.append(InboxEntry(id: id, remembered: remembered, date: Date()))
        if let data = try? JSONEncoder().encode(Array(entries.suffix(200))) {
            defaults?.set(data, forKey: inboxKey)
        }
        let today = dayKey()
        let current = defaults?.string(forKey: doneTodayKey) ?? ""
        let parts = current.split(separator: "|")
        let count = parts.count == 2 && parts[0] == Substring(today) ? (Int(parts[1]) ?? 0) : 0
        defaults?.set("\(today)|\(count + 1)", forKey: doneTodayKey)
    }

    static func doneToday() -> Int {
        let current = defaults?.string(forKey: doneTodayKey) ?? ""
        let parts = current.split(separator: "|")
        guard parts.count == 2, parts[0] == Substring(dayKey()) else { return 0 }
        return Int(parts[1]) ?? 0
    }

    static func dayKey(_ date: Date = Date()) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    static func queue(now: Date = Date()) -> [ReviewWidgetWord] {
        guard let defaults,
              let data = defaults.data(forKey: wordsKey),
              let words = try? JSONDecoder().decode([ReviewWidgetWord].self, from: data) else { return [] }
        let language = defaults.string(forKey: "learningLanguage") ?? ""
        let graded = Set(inbox().map(\.id))
        return words
            .filter { word in
                guard let id = word.id, !graded.contains(id),
                      let translation = word.translation, !translation.isEmpty,
                      WordDue.isDue(introduced: word.introduced == true, dueDate: word.dueDate, now: now) else { return false }
                return WordDue.isInLanguage(word.fromLanguage, learning: language)
            }
            .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
    }
}

struct RevealReviewCardIntent: AppIntent {
    static var title: LocalizedStringResource = "Show answer"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Word")
    var wordID: String

    init() {}
    init(wordID: String) { self.wordID = wordID }

    func perform() async throws -> some IntentResult {
        ReviewWidgetData.defaults?.set(wordID, forKey: ReviewWidgetData.revealedKey)
        return .result()
    }
}

struct GradeReviewCardIntent: AppIntent {
    static var title: LocalizedStringResource = "Grade word"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Word")
    var wordID: String

    @Parameter(title: "Remembered")
    var remembered: Bool

    init() {}
    init(wordID: String, remembered: Bool) {
        self.wordID = wordID
        self.remembered = remembered
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: wordID) {
            ReviewWidgetData.appendGrade(id: id, remembered: remembered)
        }
        ReviewWidgetData.defaults?.removeObject(forKey: ReviewWidgetData.revealedKey)
        return .result()
    }
}

struct ReviewCardEntry: TimelineEntry {
    let date: Date
    let wordID: String?
    let word: String?
    let transcription: String?
    let translation: String?
    let revealed: Bool
    let remaining: Int
    let doneToday: Int
}

struct ReviewCardProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReviewCardEntry {
        ReviewCardEntry(date: Date(), wordID: nil, word: "la orilla", transcription: "la oˈɾiʎa",
                        translation: "берег", revealed: false, remaining: 5, doneToday: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (ReviewCardEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : buildEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReviewCardEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [buildEntry()], policy: .after(next)))
    }

    private func buildEntry() -> ReviewCardEntry {
        let queue = ReviewWidgetData.queue()
        let revealedID = ReviewWidgetData.defaults?.string(forKey: ReviewWidgetData.revealedKey)
        let current = queue.first { $0.id?.uuidString == revealedID } ?? queue.first
        return ReviewCardEntry(
            date: Date(),
            wordID: current?.id?.uuidString,
            word: current?.word,
            transcription: current?.transcription,
            translation: current?.translation,
            revealed: current != nil && current?.id?.uuidString == revealedID,
            remaining: queue.count,
            doneToday: ReviewWidgetData.doneToday()
        )
    }
}

struct ReviewCardWidgetView: View {
    var entry: ReviewCardEntry
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.widgetFamily) private var family

    private var isMedium: Bool { family == .systemMedium }
    private var accent: Color { WidgetStyleReview.accent(for: colorScheme) }
    private var isAccented: Bool { renderingMode == .accented }

    var body: some View {
        Group {
            if let wordID = entry.wordID, let word = entry.word {
                if entry.revealed {
                    back(wordID: wordID, word: word)
                } else {
                    front(wordID: wordID, word: word)
                }
            } else {
                caughtUp
            }
        }
        .padding(isMedium ? 16 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) {
            if isAccented {
                Color.clear
            } else {
                WidgetStyleReview.background(for: colorScheme)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Quick review")
                .font(.custom("Onest-SemiBold", fixedSize: 12))
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            if entry.remaining > 0 {
                Text(verbatim: "\(entry.remaining)")
                    .font(.custom("Onest-Bold", fixedSize: 12))
                    .foregroundStyle(isAccented ? Color.primary : accent)
                    .widgetAccentable()
            }
        }
    }

    private func front(wordID: String, word: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            Spacer(minLength: 4)
            Text(verbatim: word)
                .font(.custom("Onest-Bold", fixedSize: isMedium ? 26 : 22))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            if isMedium, let transcription = entry.transcription, !transcription.isEmpty {
                Text(verbatim: "[\(transcription)]")
                    .font(.custom("Onest-Medium", fixedSize: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Button(intent: RevealReviewCardIntent(wordID: wordID)) {
                Text("Show answer")
                    .font(.custom("Onest-Bold", fixedSize: 13))
                    .foregroundStyle(isAccented ? Color.primary : Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(isAccented ? Color.primary.opacity(0.2) : accent))
            }
            .buttonStyle(.plain)
            .widgetAccentable()
        }
    }

    private func back(wordID: String, word: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            header
            Spacer(minLength: 2)
            Text(verbatim: word)
                .font(.custom("Onest-SemiBold", fixedSize: 14))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(verbatim: entry.translation ?? "")
                .font(.custom("Onest-Bold", fixedSize: isMedium ? 22 : 18))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                gradeButton(wordID: wordID, remembered: false)
                gradeButton(wordID: wordID, remembered: true)
            }
        }
    }

    private func gradeButton(wordID: String, remembered: Bool) -> some View {
        Button(intent: GradeReviewCardIntent(wordID: wordID, remembered: remembered)) {
            HStack(spacing: 4) {
                Image(systemName: remembered ? "checkmark" : "xmark")
                    .font(.system(size: 12, weight: .bold))
                if isMedium {
                    Text(remembered ? "I knew it" : "Forgot")
                        .font(.custom("Onest-Bold", fixedSize: 13))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isAccented ? Color.primary : (remembered ? Color.white : Color.primary))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(
                    isAccented
                        ? Color.primary.opacity(0.2)
                        : (remembered ? WidgetStyleReview.success : WidgetStyleReview.card(for: colorScheme))
                )
            )
        }
        .buttonStyle(.plain)
        .widgetAccentable()
    }

    private var caughtUp: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            Spacer(minLength: 4)
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(isAccented ? Color.primary : WidgetStyleReview.success)
                .widgetAccentable()
            Text("All caught up")
                .font(.custom("Onest-Bold", fixedSize: 17))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Group {
                if entry.doneToday > 0 {
                    Text("\(entry.doneToday) reviewed here today")
                } else {
                    Text("Nothing to review right now")
                }
            }
            .font(.custom("Onest-Medium", fixedSize: 12))
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }
    }
}

private enum WidgetStyleReview {
    static let success = Color(red: 0x22 / 255, green: 0xB1 / 255, blue: 0x5F / 255)

    static func hex(_ value: String) -> Color {
        let clean = value.replacingOccurrences(of: "#", with: "")
        let rgb = UInt64(clean, radix: 16) ?? 0
        return Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    static func accent(for scheme: ColorScheme) -> Color {
        let key = scheme == .dark ? "widget.accentDark" : "widget.accentLight"
        let fallback = scheme == .dark ? "#8B6FFF" : "#7A5AF8"
        return hex(ReviewWidgetData.defaults?.string(forKey: key) ?? fallback)
    }

    static func background(for scheme: ColorScheme) -> Color {
        scheme == .dark ? hex("#15141C") : hex("#F5F4FA")
    }

    static func card(for scheme: ColorScheme) -> Color {
        scheme == .dark ? hex("#23212E") : .white
    }
}

struct ReviewCardWidget: Widget {
    let kind: String = "ReviewCardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ReviewCardProvider()) { entry in
            ReviewCardWidgetView(entry: entry)
                .widgetURL(URL(string: "droword://open"))
        }
        .configurationDisplayName(Text("Quick review"))
        .description(Text("Flip a due word and mark it right on your Home Screen"))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

#Preview("Review small", as: .systemSmall) {
    ReviewCardWidget()
} timeline: {
    ReviewCardEntry(date: .now, wordID: "1", word: "la orilla", transcription: "la oˈɾiʎa", translation: "берег", revealed: false, remaining: 5, doneToday: 0)
    ReviewCardEntry(date: .now, wordID: "1", word: "la orilla", transcription: "la oˈɾiʎa", translation: "берег", revealed: true, remaining: 5, doneToday: 0)
    ReviewCardEntry(date: .now, wordID: nil, word: nil, transcription: nil, translation: nil, revealed: false, remaining: 0, doneToday: 4)
}

#Preview("Review medium", as: .systemMedium) {
    ReviewCardWidget()
} timeline: {
    ReviewCardEntry(date: .now, wordID: "1", word: "la orilla", transcription: "la oˈɾiʎa", translation: "берег", revealed: false, remaining: 5, doneToday: 0)
    ReviewCardEntry(date: .now, wordID: "1", word: "la orilla", transcription: "la oˈɾiʎa", translation: "берег", revealed: true, remaining: 5, doneToday: 0)
}
