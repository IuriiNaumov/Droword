import SwiftUI
import WidgetKit

struct DueEntry: TimelineEntry {
    let date: Date
    let due: Int
    let word: String?
}

struct DueProvider: TimelineProvider {
    private var defaults: UserDefaults {
        UserDefaults(suiteName: "group.com.droword.shared") ?? .standard
    }

    func placeholder(in context: Context) -> DueEntry {
        DueEntry(date: Date(), due: 5, word: "la orilla")
    }

    func getSnapshot(in context: Context, completion: @escaping (DueEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DueEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [current()], policy: .after(next)))
    }

    private func current() -> DueEntry {
        let due = defaults.integer(forKey: "watch.dueCount")
        var word: String?
        if let data = defaults.data(forKey: "watch.cards"),
           let cards = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            word = cards.first?["word"] as? String
        }
        return DueEntry(date: Date(), due: due, word: word)
    }
}

struct DrowordWatchWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DueEntry

    private let accent = Color(red: 122 / 255, green: 90 / 255, blue: 248 / 255)

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: entry.due > 0 ? "text.book.closed.fill" : "checkmark")
                        .font(.system(size: 12, weight: .semibold))
                    Text(verbatim: entry.due > 0 ? "\(entry.due)" : "")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6)
                }
            }
            .widgetAccentable()
        case .accessoryCorner:
            Image(systemName: "text.book.closed.fill")
                .font(.system(size: 20, weight: .semibold))
                .widgetLabel {
                    Text(entry.due > 0 ? "\(entry.due) to review" : "All caught up")
                }
        case .accessoryInline:
            Text(entry.due > 0 ? "\(entry.due) to review" : "All caught up")
        default:
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Droword")
                    .font(.headline)
                    .foregroundStyle(accent)
                    .widgetAccentable()
                Text(entry.due > 0 ? "\(entry.due) to review" : "All caught up")
                    .font(.body.weight(.semibold))
                if let word = entry.word, entry.due > 0 {
                    Text(verbatim: word)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct DrowordWatchWidget: Widget {
    let kind = "DrowordWatchDue"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DueProvider()) { entry in
            DrowordWatchWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Words to review")
        .description("How many words are waiting for you")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
    }
}

#Preview(as: .accessoryRectangular) {
    DrowordWatchWidget()
} timeline: {
    DueEntry(date: Date(), due: 6, word: "la orilla")
    DueEntry(date: Date(), due: 0, word: nil)
}
