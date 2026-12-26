import Foundation

enum DictionaryCSV {
    enum ImportError: Error, Equatable {
        case empty
        case noWordColumn
    }

    static let header = "Word,Translation,Type,Tag,Comment,Example,Explanation,Breakdown,Transcription,From Language,To Language,Date Added,Ease Factor,Interval Days,Repetitions,Lapses,Due Date,Introduced"

    static func export(_ words: [StoredWord]) -> String {
        let df = DateFormatting.dayFormatter
        var csv = header + "\n"
        for w in words {
            let due = w.dueDate.map { df.string(from: $0) } ?? ""
            let fields: [String] = [
                escape(w.word),
                escape(w.translation ?? ""),
                escape(w.type),
                escape(w.tag ?? ""),
                escape(w.comment ?? ""),
                escape(w.example ?? ""),
                escape(w.explanation ?? ""),
                escape(w.breakdown ?? ""),
                escape(w.transcription ?? ""),
                escape(w.fromLanguage),
                escape(w.toLanguage),
                df.string(from: w.dateAdded),
                escape(String(w.easeFactor)),
                escape(String(w.intervalDays)),
                escape(String(w.repetitions)),
                escape(String(w.lapses)),
                escape(due),
                escape(w.introduced ? "true" : "false")
            ]
            csv += fields.joined(separator: ",") + "\n"
        }
        return csv
    }

    static func escape(_ field: String) -> String {
        let needsQuoting = field.contains(",") || field.contains("\"") || field.contains("\n")
        if needsQuoting {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func words(
        from text: String,
        existing: [StoredWord],
        learningLanguage: String,
        nativeLanguage: String,
        now: Date = Date()
    ) -> Result<[StoredWord], ImportError> {
        let rows = parseRows(text)
        guard rows.count > 1 else { return .failure(.empty) }

        let header = rows[0].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func column(_ names: String...) -> Int? {
            names.lazy.compactMap { header.firstIndex(of: $0) }.first
        }

        guard let colWord = column("word", "front", "term") else { return .failure(.noWordColumn) }
        let colTranslation = column("translation", "back", "definition")
        let colType = column("type")
        let colTag = column("tag")
        let colComment = column("comment")
        let colExample = column("example")
        let colExplanation = column("explanation")
        let colBreakdown = column("breakdown")
        let colTranscription = column("transcription")
        let colFromLang = column("from language")
        let colToLang = column("to language")
        let colDate = column("date added")
        let colEase = column("ease factor")
        let colInterval = column("interval days")
        let colReps = column("repetitions")
        let colLapses = column("lapses")
        let colDue = column("due date")
        let colIntroduced = column("introduced")

        let df = DateFormatting.dayFormatter
        var seen = Set(existing.map { $0.word.lowercased() })
        var result: [StoredWord] = []

        func field(_ col: Int?, _ row: [String]) -> String? {
            guard let col, col < row.count else { return nil }
            let value = row[col].trimmingCharacters(in: .whitespaces)
            return value.isEmpty ? nil : value
        }

        for row in rows.dropFirst() {
            guard let wordText = field(colWord, row) else { continue }
            guard seen.insert(wordText.lowercased()).inserted else { continue }

            let translation = field(colTranslation, row)
            let example = field(colExample, row)
            let interval = Int(field(colInterval, row) ?? "") ?? 0
            let reps = Int(field(colReps, row) ?? "") ?? 0
            let dueDate = field(colDue, row).flatMap { df.date(from: $0) }
            let introduced = field(colIntroduced, row)?.lowercased() == "true"
                || reps > 0 || interval > 0 || dueDate != nil

            result.append(StoredWord(
                word: wordText,
                type: field(colType, row) ?? "word",
                translation: translation,
                example: example,
                explanation: field(colExplanation, row),
                breakdown: field(colBreakdown, row),
                transcription: field(colTranscription, row),
                comment: field(colComment, row),
                tag: field(colTag, row),
                dateAdded: field(colDate, row).flatMap { df.date(from: $0) } ?? now,
                fromLanguage: field(colFromLang, row) ?? learningLanguage,
                toLanguage: field(colToLang, row) ?? nativeLanguage,
                easeFactor: Double(field(colEase, row) ?? "") ?? 2.5,
                intervalDays: interval,
                repetitions: reps,
                lapses: Int(field(colLapses, row) ?? "") ?? 0,
                dueDate: dueDate,
                needsEnrichment: translation == nil,
                examples: example.map { [$0] } ?? [],
                introduced: introduced
            ))
        }
        return .success(result)
    }

    static func parseRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var currentField = ""
        var currentRow: [String] = []
        var inQuotes = false
        var i = text.startIndex

        func endRow() {
            currentRow.append(currentField)
            currentField = ""
            if !currentRow.allSatisfy({ $0.isEmpty }) {
                rows.append(currentRow)
            }
            currentRow = []
        }

        while i < text.endIndex {
            let ch = text[i]
            if inQuotes {
                if ch == "\"" {
                    let next = text.index(after: i)
                    if next < text.endIndex && text[next] == "\"" {
                        currentField.append("\"")
                        i = text.index(after: next)
                    } else {
                        inQuotes = false
                        i = text.index(after: i)
                    }
                } else {
                    currentField.append(ch)
                    i = text.index(after: i)
                }
            } else if ch == "\"" {
                inQuotes = true
                i = text.index(after: i)
            } else if ch == "," {
                currentRow.append(currentField)
                currentField = ""
                i = text.index(after: i)
            } else if ch == "\r\n" || ch == "\r" || ch == "\n" {
                endRow()
                i = text.index(after: i)
            } else {
                currentField.append(ch)
                i = text.index(after: i)
            }
        }
        endRow()
        return rows
    }
}
