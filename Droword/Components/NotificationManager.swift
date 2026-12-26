import Foundation
import UserNotifications

struct NotificationPreferences {
    let globalEnabled: Bool

    let dailyReminderEnabled: Bool
    let dailyReminderHour: Int
    let dailyReminderMinute: Int

    let vocabEnabled: Bool
    let vocabShowTranscription: Bool
    let vocabShowTranslation: Bool
    let vocabIncludeMastered: Bool
    let vocabFrequency: Int
    let vocabStartHour: Int
    let vocabStartMinute: Int
    let vocabEndHour: Int
    let vocabEndMinute: Int
    let quizEnabled: Bool

    static func fromDefaults(_ d: UserDefaults = .standard) -> NotificationPreferences {
        return NotificationPreferences(
            globalEnabled: d.bool(forKey: AppStorageKeys.notifGlobalEnabled),
            dailyReminderEnabled: d.bool(forKey: AppStorageKeys.notifDailyReminderEnabled),
            dailyReminderHour: d.object(forKey: AppStorageKeys.notifDailyReminderHour) as? Int ?? 12,
            dailyReminderMinute: d.object(forKey: AppStorageKeys.notifDailyReminderMinute) as? Int ?? 0,
            vocabEnabled: d.bool(forKey: AppStorageKeys.notifVocabEnabled),
            vocabShowTranscription: d.bool(forKey: AppStorageKeys.notifVocabShowTranscription),
            vocabShowTranslation: d.bool(forKey: AppStorageKeys.notifVocabShowTranslation),
            vocabIncludeMastered: d.bool(forKey: AppStorageKeys.notifVocabIncludeMastered),
            vocabFrequency: max(1, d.integer(forKey: AppStorageKeys.notifVocabFrequency)),
            vocabStartHour: d.object(forKey: AppStorageKeys.notifVocabStartHour) as? Int ?? 9,
            vocabStartMinute: d.object(forKey: AppStorageKeys.notifVocabStartMinute) as? Int ?? 0,
            vocabEndHour: d.object(forKey: AppStorageKeys.notifVocabEndHour) as? Int ?? 18,
            vocabEndMinute: d.object(forKey: AppStorageKeys.notifVocabEndMinute) as? Int ?? 0,
            quizEnabled: d.object(forKey: AppStorageKeys.notifQuizEnabled) as? Bool ?? true
        )
    }
}

private struct TimeSlot {
    let hour: Int
    let minute: Int
}

private struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 1 : seed }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    private enum IDs {
        static let dailyReminder = "notif.daily.reminder"
        static let vocabPrefix = "notif.vocab."
        static let dailyGoal = "daily.goal.done"
        static let inactivityPrefix = "inactive"
        static let quizPrefix = "notif.quiz."
        static let quizAnswer = "notif.quiz.answer"
    }

    enum Quiz {
        static let askCategory = "quiz.ask"
        static let answerCategory = "quiz.answer"
        static let revealAction = "quiz.reveal"
        static let rememberedAction = "quiz.remembered"
        static let forgotAction = "quiz.forgot"
        static let idKey = "quizWordID"
        static let headwordKey = "quizHeadword"
        static let answerKey = "quizAnswer"
    }

    func registerCategories() {
        let reveal = UNNotificationAction(
            identifier: Quiz.revealAction,
            title: String(localized: "Show answer"),
            options: []
        )
        let remembered = UNNotificationAction(
            identifier: Quiz.rememberedAction,
            title: String(localized: "I knew it"),
            options: []
        )
        let forgot = UNNotificationAction(
            identifier: Quiz.forgotAction,
            title: String(localized: "Forgot"),
            options: []
        )
        let ask = UNNotificationCategory(identifier: Quiz.askCategory, actions: [reveal], intentIdentifiers: [], options: [])
        let answer = UNNotificationCategory(identifier: Quiz.answerCategory, actions: [remembered, forgot], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([ask, answer])
    }

    func handleQuizAction(_ response: UNNotificationResponse) async -> Bool {
        let info = response.notification.request.content.userInfo
        guard let idString = info[Quiz.idKey] as? String, let id = UUID(uuidString: idString) else { return false }
        switch response.actionIdentifier {
        case Quiz.revealAction:
            let content = UNMutableNotificationContent()
            content.title = info[Quiz.headwordKey] as? String ?? ""
            content.body = info[Quiz.answerKey] as? String ?? ""
            content.categoryIdentifier = Quiz.answerCategory
            content.userInfo = info
            content.interruptionLevel = .passive
            let request = UNNotificationRequest(identifier: IDs.quizAnswer, content: content, trigger: nil)
            try? await UNUserNotificationCenter.current().add(request)
            return true
        case Quiz.rememberedAction, Quiz.forgotAction:
            ReviewInbox.append(id: id, remembered: response.actionIdentifier == Quiz.rememberedAction)
            await MainActor.run {
                NotificationCenter.default.post(name: .reviewInboxChanged, object: nil)
            }
            return true
        default:
            return false
        }
    }

    private static let recentWordIDsKey = "notif.recentWordIDs"
    private static let dailyReminderDays = 7
    static let wordInfoKey = "word"
    static let pathInfoKey = "path"

    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            completion?(granted)
        }
    }

    func runIfAuthorized(_ work: @escaping () -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async(execute: work)
            default:
                break
            }
        }
    }

    func rescheduleAll(
        prefs: NotificationPreferences,
        allWords: [StoredWord],
        lastActiveDate: Date?
    ) {
        cancelAll()

        guard prefs.globalEnabled else { return }

        scheduleDailyReminder(prefs: prefs, allWords: allWords)
        scheduleVocabNotifications(prefs: prefs, allWords: allWords)
        scheduleReviewDueNotifications(allWords: allWords)
        if prefs.quizEnabled {
            scheduleQuizNotifications(prefs: prefs, allWords: allWords)
        }

        if let lastActive = lastActiveDate {
            scheduleInactivityReminders(lastActive: lastActive, allWords: allWords)
        }
    }

    private func scheduleDailyReminder(prefs: NotificationPreferences, allWords: [StoredWord]) {
        guard prefs.dailyReminderEnabled else { return }

        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let era = cal.ordinality(of: .day, in: .era, for: now) ?? 1
        var rng = SeededRNG(seed: UInt64(era) &+ 77)
        let samples = allWords
            .filter { !($0.translation ?? "").isEmpty }
            .shuffled(using: &rng)

        let learning = UserDefaults.standard.string(forKey: "learningLanguage") ?? ""
        let pathState = learning.isEmpty ? nil : LearningPathState.load(language: learning)
        let weakTopic = pathState?.topWeakLabel(now: now)

        var scheduled = 0
        for dayOffset in 0...Self.dailyReminderDays {
            guard scheduled < Self.dailyReminderDays,
                  let day = cal.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = prefs.dailyReminderHour
            comps.minute = prefs.dailyReminderMinute
            guard let fire = cal.date(from: comps), fire > now else { continue }
            scheduled += 1

            let dueCount = allWords.filter {
                WordDue.isDue(introduced: $0.introduced, dueDate: $0.dueDate, now: fire)
            }.count
            let sample = samples.isEmpty ? nil : samples[dayOffset % samples.count]
            let copy = NotificationCopy.daily(
                dueCount: dueCount,
                word: sample.map { NotificationCopy.SampleWord(text: $0.word, meaning: $0.translation) },
                hour: prefs.dailyReminderHour,
                day: era + dayOffset,
                path: pathState?.reminder(dayOffset: dayOffset, now: now).map {
                    NotificationCopy.PathInfo(number: $0.number, title: $0.title, weakTopic: weakTopic)
                }
            )

            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.body
            content.sound = .default
            if copy.opensPath {
                content.userInfo = [Self.pathInfoKey: true]
            } else if let word = copy.word {
                content.userInfo = [Self.wordInfoKey: word]
            }

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(IDs.dailyReminder).\(dayOffset)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request)
        }
    }

    private func scheduleVocabNotifications(prefs: NotificationPreferences, allWords: [StoredWord]) {
        guard prefs.vocabEnabled, prefs.vocabFrequency > 0 else { return }

        let candidates = selectCandidateWords(from: allWords, includeMastered: prefs.vocabIncludeMastered)
        guard !candidates.isEmpty else { return }

        let times = distributeTimesEvenly(
            count: prefs.vocabFrequency,
            startHour: prefs.vocabStartHour,
            startMinute: prefs.vocabStartMinute,
            endHour: prefs.vocabEndHour,
            endMinute: prefs.vocabEndMinute
        )
        guard !times.isEmpty else { return }

        let daysToSchedule = max(1, min(7, (prefs.quizEnabled ? 35 : 42) / prefs.vocabFrequency))
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var allUsedIDs: [UUID] = []

        for dayOffset in 0..<daysToSchedule {
            guard let targetDay = cal.date(byAdding: .day, value: dayOffset, to: today) else { continue }

            let dailyWords = pickWordsAvoidingRepetition(
                candidates: candidates,
                count: prefs.vocabFrequency,
                seed: dayOffset
            )

            for (slotIndex, time) in times.enumerated() {
                guard slotIndex < dailyWords.count else { break }
                let word = dailyWords[slotIndex]

                let content = buildVocabContent(
                    word: word,
                    showTranscription: prefs.vocabShowTranscription,
                    showTranslation: prefs.vocabShowTranslation
                )

                var comps = cal.dateComponents([.year, .month, .day], from: targetDay)
                comps.hour = time.hour
                comps.minute = time.minute

                if dayOffset == 0,
                   let fireDate = cal.date(from: comps),
                   fireDate <= Date() {
                    continue
                }

                let id = "\(IDs.vocabPrefix)\(dayOffset).\(slotIndex)"
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                UNUserNotificationCenter.current().add(request)

                allUsedIDs.append(word.id)
            }
        }

        saveRecentlyUsedWordIDs(allUsedIDs)
    }

    private func scheduleQuizNotifications(prefs: NotificationPreferences, allWords: [StoredWord]) {
        let now = Date()
        let candidates = allWords
            .filter { $0.introduced && WordMastery.stage(of: $0) < .mastered && NotificationCopy.quizMeaning($0.translation) != nil }
            .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        guard !candidates.isEmpty else { return }

        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let hour = prefs.dailyReminderHour < 15 ? 18 : 13
        let era = cal.ordinality(of: .day, in: .era, for: now) ?? 1
        var used = 0

        for dayOffset in 0..<7 {
            guard used < candidates.count,
                  let day = cal.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = hour
            comps.minute = 30
            guard let fire = cal.date(from: comps), fire > now else { continue }

            let word = candidates[used]
            used += 1
            guard let meaning = NotificationCopy.quizMeaning(word.translation) else { continue }
            let copy = NotificationCopy.quizAsk(meaning: meaning, day: era + dayOffset)

            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.body
            content.sound = .default
            content.categoryIdentifier = Quiz.askCategory
            content.userInfo = [
                Self.wordInfoKey: word.word,
                Quiz.idKey: word.id.uuidString,
                Quiz.headwordKey: word.word,
                Quiz.answerKey: NotificationCopy.quizAnswer(transcription: word.transcription, meaning: meaning)
            ]
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "\(IDs.quizPrefix)\(dayOffset)", content: content, trigger: trigger)
            )
        }
    }

    private func buildVocabContent(
        word: StoredWord,
        showTranscription: Bool,
        showTranslation: Bool
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = word.word
        content.body = NotificationCopy.vocabBody(
            transcription: word.transcription,
            translation: word.translation,
            showTranscription: showTranscription,
            showTranslation: showTranslation
        )
        content.sound = .default
        content.userInfo = [Self.wordInfoKey: word.word]
        return content
    }

    private func selectCandidateWords(from allWords: [StoredWord], includeMastered: Bool) -> [StoredWord] {
        allWords.filter { word in
            guard let translation = word.translation, !translation.isEmpty else { return false }
            if !includeMastered {
                return word.intervalDays < 21
            }
            return true
        }
    }

    private func pickWordsAvoidingRepetition(
        candidates: [StoredWord],
        count: Int,
        seed: Int = 0
    ) -> [StoredWord] {
        let recentIDs = loadRecentlyUsedWordIDs()
        let today = Calendar.current.startOfDay(for: Date())

        let fresh = candidates.filter { !recentIDs.contains($0.id) }
        let stale = candidates.filter { recentIDs.contains($0.id) }

        let dueFresh = fresh.filter { ($0.dueDate ?? .distantPast) <= today }
        let otherFresh = fresh.filter { ($0.dueDate ?? .distantPast) > today }
        let dueStale = stale.filter { ($0.dueDate ?? .distantPast) <= today }
        let otherStale = stale.filter { ($0.dueDate ?? .distantPast) > today }

        let daySeed = UInt64(Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 1) + UInt64(seed)
        var rng = SeededRNG(seed: daySeed)

        var pool: [StoredWord] = []
        pool.append(contentsOf: dueFresh.shuffled(using: &rng))
        pool.append(contentsOf: otherFresh.shuffled(using: &rng))
        pool.append(contentsOf: dueStale.shuffled(using: &rng))
        pool.append(contentsOf: otherStale.shuffled(using: &rng))

        return Array(pool.prefix(count))
    }

    private func saveRecentlyUsedWordIDs(_ ids: [UUID]) {
        let strings = ids.map { $0.uuidString }
        let existing = UserDefaults.standard.stringArray(forKey: Self.recentWordIDsKey) ?? []
        let merged = Array((strings + existing).prefix(50))
        UserDefaults.standard.set(merged, forKey: Self.recentWordIDsKey)
    }

    private func loadRecentlyUsedWordIDs() -> Set<UUID> {
        let strings = UserDefaults.standard.stringArray(forKey: Self.recentWordIDsKey) ?? []
        return Set(strings.compactMap { UUID(uuidString: $0) })
    }

    private func distributeTimesEvenly(
        count: Int,
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int
    ) -> [TimeSlot] {
        let startMins = startHour * 60 + startMinute
        let endMins = endHour * 60 + endMinute
        let totalRange = endMins - startMins

        guard count > 0, totalRange > 0 else { return [] }

        let intervalSize = Double(totalRange) / Double(count)

        let daySeed = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        var rng = SeededRNG(seed: UInt64(daySeed + 999))

        var slots: [TimeSlot] = []
        for i in 0..<count {
            let intervalStart = Double(startMins) + Double(i) * intervalSize
            let intervalEnd = intervalStart + intervalSize

            let midpoint = (intervalStart + intervalEnd) / 2.0
            let jitterRange = intervalSize * 0.25
            let jitter = Double(rng.next() % 1000) / 1000.0 * jitterRange * 2.0 - jitterRange

            let minuteOfDay = Int(max(Double(startMins), min(Double(endMins), midpoint + jitter)))

            slots.append(TimeSlot(hour: minuteOfDay / 60, minute: minuteOfDay % 60))
        }

        return slots
    }

    private enum ReviewDueIDs {
        static let prefix = "notif.reviewdue."
    }

    private func scheduleReviewDueNotifications(allWords: [StoredWord]) {
        let cal = Calendar.current
        let now = Date()

        let upcoming = allWords.compactMap { w -> (due: Date, word: String)? in
            guard WordDue.isUpcoming(introduced: w.introduced, dueDate: w.dueDate, now: now),
                  let due = w.dueDate else { return nil }
            return (due, w.word)
        }
        guard !upcoming.isEmpty else { return }

        var perDay: [Date: (earliest: Date, count: Int, word: String)] = [:]
        for item in upcoming {
            let day = cal.startOfDay(for: item.due)
            if let existing = perDay[day] {
                let earlier = item.due < existing.earliest
                perDay[day] = (
                    earlier ? item.due : existing.earliest,
                    existing.count + 1,
                    earlier ? item.word : existing.word
                )
            } else {
                perDay[day] = (item.due, 1, item.word)
            }
        }

        let sortedDays = perDay.keys.sorted().prefix(7)

        for (i, day) in sortedDays.enumerated() {
            guard let info = perDay[day] else { continue }
            let fireDate = max(info.earliest, now.addingTimeInterval(60))
            let copy = NotificationCopy.reviewDue(count: info.count, word: info.word, index: i)

            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.body
            content.sound = .default
            content.badge = NSNumber(value: info.count)
            if let word = copy.word {
                content.userInfo = [Self.wordInfoKey: word]
            }

            var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            comps.second = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(ReviewDueIDs.prefix)\(i)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request)
        }
    }

    func scheduleInactivityReminders(lastActive: Date, allWords: [StoredWord] = []) {
        let center = UNUserNotificationCenter.current()
        let daysOffsets = [3, 7, 14, 30]
        let ids = daysOffsets.map { "\(IDs.inactivityPrefix).\($0)d" }
        center.removePendingNotificationRequests(withIdentifiers: ids)

        let cal = Calendar.current
        let anchor = cal.date(bySettingHour: 19, minute: 0, second: 0, of: cal.startOfDay(for: lastActive)) ?? lastActive
        let word = allWords.randomElement()?.word

        for (i, d) in daysOffsets.enumerated() {
            let id = "\(IDs.inactivityPrefix).\(d)d"
            let fire = cal.date(byAdding: .day, value: d, to: anchor)
                ?? Date().addingTimeInterval(Double(d) * 86400)
            guard fire > Date() else { continue }

            let copy = NotificationCopy.inactivity(
                atIndex: i,
                totalWords: allWords.count,
                word: word
            )
            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.body
            content.sound = .default
            if let word = copy.word {
                content.userInfo = [Self.wordInfoKey: word]
            }

            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(5, fire.timeIntervalSinceNow),
                repeats: false
            )
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    func scheduleDailyGoalCompletion() {
        guard UserDefaults.standard.bool(forKey: AppStorageKeys.notifGlobalEnabled) else { return }

        let copy = NotificationCopy.goal()
        let content = UNMutableNotificationContent()
        content.title = copy.title
        content.body = copy.body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: IDs.dailyGoal, content: content, trigger: trigger)
        )
    }

    func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func clearBadge() {
        let center = UNUserNotificationCenter.current()
        center.setBadgeCount(0)
        center.removeAllDeliveredNotifications()
    }
}
