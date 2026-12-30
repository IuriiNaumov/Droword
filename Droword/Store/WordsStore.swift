import Foundation
import Combine
import WidgetKit

struct StoredWord: Identifiable, Codable, Equatable {
    let id: UUID
    var word: String
    var type: String
    var translation: String?
    var example: String?
    var comment: String?
    var explanation: String?
    var breakdown: String?
    var transcription: String?
    var tag: String?
    var dateAdded: Date = Date()
    var fromLanguage: String
    var toLanguage: String
    var easeFactor: Double = 2.5
    var intervalDays: Int = 0
    var repetitions: Int = 0
    var lapses: Int = 0
    var dueDate: Date? = nil
    var needsEnrichment: Bool = false
    var examples: [String] = []
    var collocations: [String] = []
    var synonyms: [String] = []
    var antonyms: [String] = []
    var mnemonic: String? = nil
    var forms: [String] = []
    var formsResolved: Bool = false
    var reaction: String? = nil
    var context: String? = nil
    var conjugations: [ConjugationTense]? = nil

    var introduced: Bool = false

    init(
        id: UUID = UUID(),
        word: String,
        type: String,
        translation: String?,
        example: String?,
        explanation: String? = nil,
        breakdown: String? = nil,
        transcription: String? = nil,
        comment: String? = nil,
        tag: String? = nil,
        dateAdded: Date = Date(),
        fromLanguage: String,
        toLanguage: String,
        easeFactor: Double = 2.5,
        intervalDays: Int = 0,
        repetitions: Int = 0,
        lapses: Int = 0,
        dueDate: Date? = nil,
        needsEnrichment: Bool = false,
        examples: [String] = [],
        collocations: [String] = [],
        synonyms: [String] = [],
        antonyms: [String] = [],
        mnemonic: String? = nil,
        forms: [String] = [],
        formsResolved: Bool = false,
        reaction: String? = nil,
        introduced: Bool = false,
        context: String? = nil
    ) {
        self.id = id
        self.word = word
        self.type = type
        self.translation = translation
        self.example = example
        self.explanation = explanation
        self.breakdown = breakdown
        self.transcription = transcription
        self.comment = comment
        self.tag = tag
        self.dateAdded = dateAdded
        self.fromLanguage = fromLanguage
        self.toLanguage = toLanguage
        self.easeFactor = easeFactor
        self.intervalDays = intervalDays
        self.repetitions = repetitions
        self.lapses = lapses
        self.dueDate = dueDate
        self.needsEnrichment = needsEnrichment
        self.examples = examples
        self.collocations = collocations
        self.synonyms = synonyms
        self.antonyms = antonyms
        self.mnemonic = mnemonic
        self.forms = forms
        self.formsResolved = formsResolved
        self.reaction = reaction
        self.introduced = introduced
        self.context = context
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        word = try container.decode(String.self, forKey: .word)
        type = try container.decode(String.self, forKey: .type)
        translation = try container.decodeIfPresent(String.self, forKey: .translation)
        example = try container.decodeIfPresent(String.self, forKey: .example)
        comment = try container.decodeIfPresent(String.self, forKey: .comment)
        explanation = try container.decodeIfPresent(String.self, forKey: .explanation)
        breakdown = try container.decodeIfPresent(String.self, forKey: .breakdown)
        transcription = try container.decodeIfPresent(String.self, forKey: .transcription)
        tag = try container.decodeIfPresent(String.self, forKey: .tag)
        dateAdded = try container.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date()
        fromLanguage = try container.decode(String.self, forKey: .fromLanguage)
        toLanguage = try container.decode(String.self, forKey: .toLanguage)
        easeFactor = try container.decodeIfPresent(Double.self, forKey: .easeFactor) ?? 2.5
        intervalDays = try container.decodeIfPresent(Int.self, forKey: .intervalDays) ?? 0
        repetitions = try container.decodeIfPresent(Int.self, forKey: .repetitions) ?? 0
        lapses = try container.decodeIfPresent(Int.self, forKey: .lapses) ?? 0
        dueDate = try container.decodeIfPresent(Date.self, forKey: .dueDate)
        needsEnrichment = try container.decodeIfPresent(Bool.self, forKey: .needsEnrichment) ?? false
        let decoded = try container.decodeIfPresent([String].self, forKey: .examples) ?? []
        if let ex = example, !ex.isEmpty {
            examples = [ex]
        } else if let first = decoded.first(where: { !$0.isEmpty }) {
            example = first
            examples = [first]
        } else {
            examples = []
        }
        collocations = try container.decodeIfPresent([String].self, forKey: .collocations) ?? []
        synonyms = try container.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        antonyms = try container.decodeIfPresent([String].self, forKey: .antonyms) ?? []
        mnemonic = try container.decodeIfPresent(String.self, forKey: .mnemonic)
        forms = try container.decodeIfPresent([String].self, forKey: .forms) ?? []
        formsResolved = try container.decodeIfPresent(Bool.self, forKey: .formsResolved) ?? false
        reaction = try container.decodeIfPresent(String.self, forKey: .reaction)
        context = try container.decodeIfPresent(String.self, forKey: .context)
        conjugations = try container.decodeIfPresent([ConjugationTense].self, forKey: .conjugations)

        introduced = try container.decodeIfPresent(Bool.self, forKey: .introduced) ?? (repetitions > 0 || intervalDays > 0)
    }
}

let appGroupID = "group.com.droword.shared"

@MainActor
final class WordsStore: ObservableObject {
    @Published private(set) var words: [StoredWord] = [] {
        didSet {
            if hasLoaded {
                revision += 1
                scheduleSave()
            }
        }
    }

    @Published private(set) var totalWordsAdded: Int = 0 {
        didSet { if hasLoaded { scheduleSave() } }
    }

    @Published private(set) var revision: Int = 0

    private let storageKey = "WordsStore.words"
    private let totalKey = "WordsStore.totalWordsAdded"
    private static let migrationKey = "WordsStore.migratedToAppGroup"
    private static let fileMigrationKey = "WordsStore.migratedToFile"
    private static let autoIntroduceKey = "WordsStore.autoIntroducedPending"
    private var hasLoaded = false
    private var saveTask: Task<Void, Never>?
    private var savesSinceBackup = 0
    private var lastWidgetReloadAt: Date = .distantPast
    private var lastLoadedFileModification: Date?
    private var iCloudPullRunning = false
    private var pendingFormLookups: [UUID] = []
    private var activeFormLookups = 0

    private let sharedDefaults: UserDefaults
    private let legacyDefaults: UserDefaults
    private let directory: URL
    private let syncsWithICloud: Bool

    static var defaultDirectory: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var wordsFileURL: URL { directory.appendingPathComponent("words.json") }
    private var backupFileURL: URL { directory.appendingPathComponent("words_backup.json") }

    init(
        directory: URL? = nil,
        sharedDefaults: UserDefaults? = nil,
        legacyDefaults: UserDefaults = .standard,
        syncsWithICloud: Bool = true
    ) {
        self.directory = directory ?? Self.defaultDirectory
        self.sharedDefaults = sharedDefaults ?? UserDefaults(suiteName: appGroupID) ?? .standard
        self.legacyDefaults = legacyDefaults
        self.syncsWithICloud = syncsWithICloud
        migrateIfNeeded()
        load()
        autoIntroducePendingWordsIfNeeded()
    }

    func add(_ word: StoredWord) {
        var w = word
        if w.introduced, w.dueDate == nil {
            w.dueDate = Date()
        }
        words.append(w)
        totalWordsAdded += 1
        Analytics.track("word_added", ["total": Analytics.bucket(words.count)])
        UserDefaults.standard.set(true, forKey: AppStorageKeys.hasEverAddedWord)
        TTSPlayer.prefetch(w.word, language: w.fromLanguage)
    }

    func remove(_ word: StoredWord) {
        words.removeAll { $0.id == word.id }
    }

    func removeMultiple(ids: Set<UUID>) {
        words.removeAll { ids.contains($0.id) }
    }

    func clear() {
        words.removeAll()
    }

    func update(_ word: StoredWord) {
        guard let index = words.firstIndex(where: { $0.id == word.id }) else { return }
        words[index] = word
    }

    func clearTag(_ name: String) {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        var copy = words
        var changed = false
        for i in copy.indices {
            if let tag = copy[i].tag,
               tag.caseInsensitiveCompare(normalized) == .orderedSame {
                copy[i].tag = nil
                changed = true
            }
        }
        if changed { words = copy }
    }

    private func migrateIfNeeded() {
        let shared = sharedDefaults

        if !shared.bool(forKey: Self.migrationKey) {
            let standard = legacyDefaults
            if let data = standard.data(forKey: storageKey) {
                shared.set(data, forKey: storageKey)
            }
            let total = standard.integer(forKey: totalKey)
            if total > 0 {
                shared.set(total, forKey: totalKey)
            }
            shared.set(true, forKey: Self.migrationKey)
        }

        if !shared.bool(forKey: Self.fileMigrationKey) {
            if let data = shared.data(forKey: storageKey) {
                try? data.write(to: wordsFileURL, options: .atomic)
            }
            shared.set(true, forKey: Self.fileMigrationKey)
        }
    }

    private func autoIntroducePendingWordsIfNeeded() {
        let shared = sharedDefaults
        guard !shared.bool(forKey: Self.autoIntroduceKey) else { return }
        shared.set(true, forKey: Self.autoIntroduceKey)

        var copy = words
        var changed = false
        for i in copy.indices where !copy[i].introduced {
            copy[i].introduced = true
            changed = true
        }
        if changed {
            words = copy
        }
    }

    private func load() {

        if let data = try? Data(contentsOf: wordsFileURL) {
            do {
                words = try JSONDecoder().decode([StoredWord].self, from: data)
                totalWordsAdded = sharedDefaults.integer(forKey: totalKey)
                lastLoadedFileModification = fileModificationDate()
                hasLoaded = true
                return
            } catch {
                let keepURL = directory.appendingPathComponent("words_unreadable.json")
                try? FileManager.default.removeItem(at: keepURL)
                try? FileManager.default.copyItem(at: wordsFileURL, to: keepURL)
            }
        }

        if let backupData = try? Data(contentsOf: backupFileURL),
           let decoded = try? JSONDecoder().decode([StoredWord].self, from: backupData) {
            words = decoded
            totalWordsAdded = sharedDefaults.integer(forKey: totalKey)
            lastLoadedFileModification = fileModificationDate()
            hasLoaded = true
            return
        }

        if let data = sharedDefaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([StoredWord].self, from: data) {
            words = decoded
        }

        totalWordsAdded = sharedDefaults.integer(forKey: totalKey)
        lastLoadedFileModification = fileModificationDate()
        hasLoaded = true
    }

    private func fileModificationDate() -> Date? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: wordsFileURL.path)
        return attrs?[.modificationDate] as? Date
    }

    func reloadFromDisk(force: Bool = false) {
        reloadLocalFile(force: force)
        guard syncsWithICloud, WordsICloudSync.isEnabled, !iCloudPullRunning else { return }
        iCloudPullRunning = true
        let fileURL = wordsFileURL
        Task.detached(priority: .utility) { [weak self] in
            let remote = WordsICloudSync.pullIfNewer(than: fileURL)
            await self?.applyICloudPull(remote)
        }
    }

    private func applyICloudPull(_ remote: [StoredWord]?) {
        iCloudPullRunning = false
        guard let remote, remote != words else { return }
        words = remote
        lastLoadedFileModification = fileModificationDate()
        hasLoaded = true
        persistNow(forceBackup: true, forceWidgetReload: true)
    }

    private func reloadLocalFile(force: Bool) {
        if !force,
           let mod = fileModificationDate(),
           let last = lastLoadedFileModification,
           mod <= last {
            return
        }
        guard let data = try? Data(contentsOf: wordsFileURL),
              let decoded = try? JSONDecoder().decode([StoredWord].self, from: data) else {
            if force { revision += 1 }
            return
        }
        if decoded != words {
            hasLoaded = false
            words = decoded
            totalWordsAdded = sharedDefaults.integer(forKey: totalKey)
            hasLoaded = true
        } else if force {
            revision += 1
        }
        lastLoadedFileModification = fileModificationDate()
    }

    func flushPendingSave() {
        saveTask?.cancel()
        saveTask = nil
        persistNow(forceBackup: true, forceWidgetReload: true, waitForFile: true)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.persistNow(forceBackup: false, forceWidgetReload: false)
        }
    }

    private func persistNow(forceBackup: Bool, forceWidgetReload: Bool, waitForFile: Bool = false) {
        let copy = words
        let total = totalWordsAdded
        let totalKey = self.totalKey
        let defaults = sharedDefaults
        let fileURL = wordsFileURL
        let backupURL = backupFileURL
        let pushesToICloud = syncsWithICloud
        savesSinceBackup += 1
        let writeBackup = forceBackup || savesSinceBackup >= 10
        if writeBackup { savesSinceBackup = 0 }

        let shouldReloadWidget: Bool
        if forceWidgetReload {
            shouldReloadWidget = true
            lastWidgetReloadAt = Date()
        } else if Date().timeIntervalSince(lastWidgetReloadAt) >= 30 {
            shouldReloadWidget = true
            lastWidgetReloadAt = Date()
        } else {
            shouldReloadWidget = false
        }

        let widgetPayload = Self.makeWidgetSnapshot(from: copy)

        let encoded = waitForFile ? try? JSONEncoder().encode(copy) : nil
        if let encoded {
            Self.write(encoded, to: fileURL, backup: writeBackup ? backupURL : nil)
            lastLoadedFileModification = fileModificationDate()
            if let snapshotData = try? JSONEncoder().encode(widgetPayload) {
                defaults.set(snapshotData, forKey: "WordsStore.words")
            }
            defaults.set(total, forKey: totalKey)
        }

        Task.detached(priority: .utility) {
            if encoded == nil, let data = try? JSONEncoder().encode(copy) {
                Self.write(data, to: fileURL, backup: writeBackup ? backupURL : nil)
            }
            if pushesToICloud {
                WordsICloudSync.push(localFileURL: fileURL)
            }

            if let snapshotData = try? JSONEncoder().encode(widgetPayload) {
                defaults.set(snapshotData, forKey: "WordsStore.words")
            }
            defaults.set(total, forKey: totalKey)
            await MainActor.run {
                StudyActivityStore.shared.writeToAppGroup()
            }
            if shouldReloadWidget {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    private nonisolated static func write(_ data: Data, to fileURL: URL, backup: URL?) {
        try? data.write(to: fileURL, options: .atomic)
        if let backup {
            try? data.write(to: backup, options: .atomic)
        }
    }

    private struct WidgetSnapshotWord: Codable {
        let id: UUID
        let word: String
        let transcription: String?
        let translation: String?
        let dueDate: Date?
        let dateAdded: Date
        let introduced: Bool
        let fromLanguage: String?
    }

    private static func makeWidgetSnapshot(from words: [StoredWord]) -> [WidgetSnapshotWord] {

        words.map {
            WidgetSnapshotWord(
                id: $0.id,
                word: $0.word,
                transcription: $0.transcription,
                translation: $0.translation,
                dueDate: $0.dueDate,
                dateAdded: $0.dateAdded,
                introduced: $0.introduced,
                fromLanguage: $0.fromLanguage
            )
        }
    }

    func setReaction(for id: UUID, reaction: String?) {
        guard let idx = words.firstIndex(where: { $0.id == id }) else { return }
        var w = words[idx]
        w.reaction = reaction
        words[idx] = w
    }

    func enrichWord(id: UUID, translation: String, example: String, type: String, explanation: String?, breakdown: String?, transcription: String?, collocations: [String] = [], synonyms: [String] = [], antonyms: [String] = [], mnemonic: String? = nil, forms: [String] = [], formsResolved: Bool = false) {
        guard let idx = words.firstIndex(where: { $0.id == id }) else { return }
        var w = words[idx]
        w.translation = translation
        w.example = example
        w.type = type
        w.explanation = explanation
        w.breakdown = breakdown
        w.transcription = transcription
        w.collocations = collocations
        w.synonyms = synonyms
        w.antonyms = antonyms
        w.mnemonic = mnemonic
        w.forms = forms
        w.formsResolved = formsResolved
        w.needsEnrichment = false
        w.examples = example.isEmpty ? [] : [example]
        words[idx] = w
    }

    func scheduleFormLookup(id: UUID) {
        guard let word = words.first(where: { $0.id == id }) else { return }
        guard !word.formsResolved else { return }
        guard !Self.exampleSentences(of: word).isEmpty else { return }
        if pendingFormLookups.contains(id) {
            pumpFormLookups()
            return
        }
        pendingFormLookups.append(id)
        pumpFormLookups()
    }

    private func pumpFormLookups() {
        guard NetworkMonitor.shared.isConnected else { return }
        while activeFormLookups < 2, !pendingFormLookups.isEmpty {
            let id = pendingFormLookups.removeFirst()
            guard let word = words.first(where: { $0.id == id }), !word.formsResolved else { continue }
            let sentences = Self.exampleSentences(of: word)
            guard !sentences.isEmpty else { continue }
            let headword = word.word
            let language = word.fromLanguage
            activeFormLookups += 1
            Task { @MainActor in
                defer {
                    activeFormLookups -= 1
                    pumpFormLookups()
                }
                do {
                    let forms = try await fetchWordForms(
                        word: headword,
                        sentences: sentences,
                        learningLanguage: language
                    )
                    applyResolvedForms(id: id, forms: forms)
                } catch {
                    return
                }
            }
        }
    }

    private func applyResolvedForms(id: UUID, forms: [String]) {
        guard let idx = words.firstIndex(where: { $0.id == id }) else { return }
        var w = words[idx]
        guard !w.formsResolved else { return }
        w.forms = forms
        w.formsResolved = true
        words[idx] = w
    }

    private static func exampleSentences(of word: StoredWord) -> [String] {
        let stored = word.examples
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !stored.isEmpty { return stored }
        let single = word.example?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return single.isEmpty ? [] : [single]
    }

    static func activityDays(from words: [StoredWord]) -> Set<Date> {
        StudyActivityStore.shared.ensureMigrated(from: words)
        return StudyActivityStore.shared.activityDates()
    }

    var newWords: [StoredWord] {
        words
            .filter { !$0.introduced && ($0.translation?.isEmpty == false) }
            .sorted { $0.dateAdded < $1.dateAdded }
    }

    func markIntroduced(ids: [UUID]) {
        guard !ids.isEmpty else { return }
        let now = Date()
        var copy = words
        var changed = false
        var newlyIntroduced = 0
        for id in ids {
            guard let idx = copy.firstIndex(where: { $0.id == id }) else { continue }
            guard !copy[idx].introduced else { continue }
            copy[idx].introduced = true
            copy[idx].dueDate = now
            newlyIntroduced += 1
            changed = true
        }
        if changed {
            words = copy
            DailyLimitsManager.recordNewWordsIntroduced(newlyIntroduced)
        }
    }

    func updateScheduling(for id: UUID,
                          easeFactor: Double,
                          intervalDays: Int,
                          repetitions: Int,
                          lapses: Int,
                          dueDate: Date?) {
        guard let idx = words.firstIndex(where: { $0.id == id }) else { return }
        var w = words[idx]
        w.easeFactor = easeFactor
        w.intervalDays = intervalDays
        w.repetitions = repetitions
        w.lapses = lapses
        w.dueDate = dueDate
        words[idx] = w
    }

    func bringStoryReviewCloser(id: UUID, remembered: Bool) {
        guard let idx = words.firstIndex(where: { $0.id == id }) else { return }
        var word = words[idx]
        guard word.introduced else { return }
        let now = Date()
        let calendar = Calendar.current
        if remembered {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
            guard let due = word.dueDate, due > calendar.date(byAdding: .day, value: 1, to: tomorrow) ?? tomorrow else { return }
            word.dueDate = tomorrow
        } else {
            word.dueDate = calendar.date(byAdding: .minute, value: 10, to: now) ?? now
        }
        words[idx] = word
    }
}
