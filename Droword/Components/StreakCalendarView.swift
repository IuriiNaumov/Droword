import SwiftUI

private struct DayActivity: Identifiable {
    var id: Date { date }
    let date: Date
    let wordsAdded: Int
    let studied: Bool
    let isFuture: Bool
    let isToday: Bool
    let studySeconds: Int
    let words: [String]

    var isActive: Bool { studied || wordsAdded > 0 }
}

private struct CalendarStats {
    var activeDays: Int = 0
    var wordsAdded: Int = 0
    var studySeconds: Int = 0
}

private struct MonthData {
    let year: Int
    let month: Int
    let title: String
    let weekRows: [[DayActivity?]]
}

struct StreakCalendarView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var studyTimeTracker: StudyTimeTracker
    @ObservedObject private var activity = StudyActivityStore.shared

    @State private var selectedDay: DayActivity? = nil
    @State private var cachedStats = CalendarStats()

    @State private var displayedMonth: Date = Date()
    @State private var cachedMonthData: MonthData? = nil
    @State private var cachedEarliestDate: Date? = nil

    private static var weekdaySymbols: [String] {
        var cal = Calendar.current
        cal.locale = AppLanguage.locale
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            statsRow

            monthCalendarView

            if let day = selectedDay, !day.isFuture {
                selectedDayCard(day: day)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onAppear(perform: rebuildAll)
        .onChange(of: activity.dayKeys) { rebuildAll() }
        .onChange(of: store.words.count) { rebuildAll() }
        .onChange(of: displayedMonth) {
            selectedDay = nil
            rebuildMonthCalendar()
        }
    }

    private func rebuildAll() {
        rebuildEarliestDate()
        rebuildMonthCalendar()
        if let selected = selectedDay {
            selectedDay = cachedMonthData?.weekRows.joined().compactMap { $0 }.first { $0.date == selected.date }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            statTile(value: "\(cachedStats.activeDays)", label: "Active days")
            statTile(value: "\(cachedStats.wordsAdded)", label: "Words added")
            statTile(value: StudyTimeTracker.format(seconds: cachedStats.studySeconds), label: "Time in app")
        }
    }

    private func statTile(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(themeStore.display(22))
                .foregroundStyle(themeStore.mainText)
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(themeStore.regular(12))
                .foregroundStyle(themeStore.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .cleanCard(themeStore: themeStore)
    }

    private var monthCalendarView: some View {
        VStack(alignment: .leading, spacing: 10) {
            monthNavigationHeader
            weekdayHeaderRow

            if let data = cachedMonthData {
                monthDayGrid(data: data)
            }
        }
    }

    private var monthNavigationHeader: some View {
        HStack {
            monthButton(systemName: "chevron.left", enabled: canGoBack, step: -1)
            Spacer()
            Text(cachedMonthData?.title ?? "")
                .font(themeStore.bold(17))
                .foregroundStyle(themeStore.mainText)
            Spacer()
            monthButton(systemName: "chevron.right", enabled: canGoForward, step: 1)
        }
    }

    private func monthButton(systemName: String, enabled: Bool, step: Int) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.25)) {
                if let month = Calendar.current.date(byAdding: .month, value: step, to: displayedMonth) {
                    displayedMonth = month
                }
            }
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(themeStore.mainText.opacity(enabled ? 1 : 0.2))
                .frame(width: 36, height: 36)
                .background(Circle().fill(themeStore.isGlass ? Color.clear : themeStore.cardBg))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var canGoBack: Bool {
        guard let earliest = cachedEarliestDate else { return false }
        let cal = Calendar.current
        let earliestMonth = cal.dateInterval(of: .month, for: earliest)?.start ?? earliest
        let currentDisplayStart = cal.dateInterval(of: .month, for: displayedMonth)?.start ?? displayedMonth
        return currentDisplayStart > earliestMonth
    }

    private var canGoForward: Bool {
        let cal = Calendar.current
        let currentMonthStart = cal.dateInterval(of: .month, for: Date())?.start ?? Date()
        let displayStart = cal.dateInterval(of: .month, for: displayedMonth)?.start ?? displayedMonth
        return displayStart < currentMonthStart
    }

    private var weekdayHeaderRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(Self.weekdaySymbols.enumerated()), id: \.offset) { _, day in
                Text(day)
                    .font(themeStore.medium(12))
                    .foregroundStyle(themeStore.secondaryText)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func monthDayGrid(data: MonthData) -> some View {
        VStack(spacing: 6) {
            ForEach(0..<data.weekRows.count, id: \.self) { rowIndex in
                let weekRow = data.weekRows[rowIndex]

                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { colIndex in
                        if let day = weekRow[colIndex] {
                            monthDayCell(day: day)
                                .frame(maxWidth: .infinity)
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                        }
                    }
                }
            }
        }
    }

    private func monthDayCell(day: DayActivity) -> some View {
        let dayNum = Calendar.current.component(.day, from: day.date)
        let isSelected = selectedDay?.date == day.date
        let accent = themeStore.mainAccentColor

        return ZStack {
            Circle()
                .fill(cellFill(for: day))
                .frame(width: 36, height: 36)
                .overlay {
                    if day.isToday && !day.isActive {
                        Circle().strokeBorder(accent, lineWidth: 2)
                    }
                }
                .overlay {
                    if isSelected {
                        Circle()
                            .stroke(themeStore.mainText, lineWidth: 2)
                            .padding(-4)
                    }
                }

            Text("\(dayNum)")
                .font(day.isActive || day.isToday ? themeStore.bold(14) : themeStore.medium(14))
                .foregroundStyle(cellText(for: day))
        }
        .frame(height: 44)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !day.isFuture else { return }
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedDay = isSelected ? nil : day
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.selectedDayFormatter.string(from: day.date)))
        .accessibilityValue(day.isActive ? Text("Studied") : Text(""))
        .accessibilityAddTraits(day.isFuture ? [] : .isButton)
    }

    private func cellFill(for day: DayActivity) -> Color {
        if day.isFuture { return .clear }
        if day.isActive { return themeStore.mainAccentColor }
        if day.isToday { return themeStore.mainAccentColor.opacity(0.18) }
        return themeStore.mainAccentColor.opacity(0.07)
    }

    private func cellText(for day: DayActivity) -> Color {
        if day.isFuture { return themeStore.secondaryText.opacity(0.35) }
        if day.isActive { return .white }
        if day.isToday { return themeStore.mainAccentColor }
        return themeStore.mainText
    }

    private static var monthTitleFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = AppLanguage.locale
        f.setLocalizedDateFormatFromTemplate("LLLLyyyy")
        return f
    }

    private static var selectedDayFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = AppLanguage.locale
        f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return f
    }

    private func selectedDayCard(day: DayActivity) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(Self.selectedDayFormatter.string(from: day.date))
                    .font(themeStore.bold(16))
                    .foregroundStyle(themeStore.mainText)
                Spacer()
                if day.isToday {
                    Text("Today")
                        .font(themeStore.medium(12))
                        .foregroundStyle(themeStore.mainAccentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(themeStore.mainAccentColor.opacity(0.12)))
                }
            }

            if day.isActive || day.studySeconds >= 60 {
                HStack(spacing: 14) {
                    if day.studied {
                        dayFact(icon: "bolt.fill", text: Text("Studied"))
                    }
                    if day.wordsAdded > 0 {
                        dayFact(icon: "plus.circle.fill", text: Text("\(day.wordsAdded) words"))
                    }
                    if day.studySeconds >= 60 {
                        dayFact(icon: "clock.fill", text: Text("\(day.studySeconds / 60) min"))
                    }
                }

                if !day.words.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(Array(day.words.enumerated()), id: \.offset) { _, word in
                            wordChip(word)
                        }
                        if day.wordsAdded > day.words.count {
                            wordChip("+\(day.wordsAdded - day.words.count)")
                        }
                    }
                }
            } else {
                Text("No activity")
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private func dayFact(icon: String, text: Text) -> some View {
        Label {
            text
        } icon: {
            Image(systemName: icon)
        }
        .font(themeStore.medium(14))
        .foregroundStyle(themeStore.mainText)
    }

    private func wordChip(_ text: String) -> some View {
        Text(text)
            .font(themeStore.medium(13))
            .foregroundStyle(themeStore.mainText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(themeStore.mainAccentColor.opacity(0.1)))
    }

    private func rebuildEarliestDate() {
        StudyActivityStore.shared.ensureMigrated(from: store.words)
        let wordMin = store.words.lazy.map(\.dateAdded).min()
        let studyMin = StudyActivityStore.shared.activityDates().min()
        cachedEarliestDate = [wordMin, studyMin].compactMap { $0 }.min()
    }

    private func rebuildMonthCalendar() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let year = cal.component(.year, from: displayedMonth)
        let month = cal.component(.month, from: displayedMonth)

        guard let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let daysRange = cal.range(of: .day, in: .month, for: firstOfMonth) else { return }

        let daysInMonth = daysRange.count
        let firstWeekday = cal.component(.weekday, from: firstOfMonth)
        let dayOffset = (firstWeekday - cal.firstWeekday + 7) % 7

        let grouped = Dictionary(grouping: store.words) { cal.startOfDay(for: $0.dateAdded) }
        let lastOfMonth = cal.date(byAdding: .day, value: daysInMonth - 1, to: firstOfMonth) ?? firstOfMonth
        let studySeconds = studyTimeTracker.secondsForDateRange(from: firstOfMonth, to: lastOfMonth)

        var allDays: [DayActivity] = []
        var stats = CalendarStats()
        for dayNum in 1...daysInMonth {
            guard let date = cal.date(from: DateComponents(year: year, month: month, day: dayNum)) else { continue }
            let startOfDate = cal.startOfDay(for: date)
            let wordsForDay = (grouped[startOfDate] ?? []).sorted { $0.dateAdded < $1.dateAdded }
            let day = DayActivity(
                date: startOfDate,
                wordsAdded: wordsForDay.count,
                studied: activity.studied(on: startOfDate),
                isFuture: startOfDate > today,
                isToday: startOfDate == today,
                studySeconds: studySeconds[startOfDate] ?? 0,
                words: wordsForDay.prefix(6).map(\.word)
            )
            if !day.isFuture {
                if day.isActive { stats.activeDays += 1 }
                stats.wordsAdded += day.wordsAdded
                stats.studySeconds += day.studySeconds
            }
            allDays.append(day)
        }

        var weekRows: [[DayActivity?]] = []
        var currentRow: [DayActivity?] = Array(repeating: nil, count: dayOffset)
        for day in allDays {
            currentRow.append(day)
            if currentRow.count == 7 {
                weekRows.append(currentRow)
                currentRow = []
            }
        }
        if !currentRow.isEmpty {
            while currentRow.count < 7 { currentRow.append(nil) }
            weekRows.append(currentRow)
        }

        cachedMonthData = MonthData(
            year: year, month: month,
            title: Self.monthTitleFormatter.string(from: firstOfMonth).capitalized(with: .current),
            weekRows: weekRows
        )
        cachedStats = stats
    }
}

#Preview {
    let themeStore = ThemeStore()
    ScrollView {
        StreakCalendarView()
            .padding()
    }
    .background(themeStore.appBg)
    .environmentObject(WordsStore())
    .environmentObject(themeStore)
    .environmentObject(StudyTimeTracker.shared)
}
