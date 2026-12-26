import Foundation

enum HomeSoftCover: String, Identifiable, Equatable {
    case firstWords
    case coachMarks
    case reminderInvite
    case reminderTime
    case weeklyRecap
    case studyExtras
    case suggestedIntro
    case proInvite
    case motivationalPaywall

    var id: String { rawValue }

    var priority: Int {
        switch self {
        case .firstWords: return 0
        case .coachMarks: return 1
        case .reminderInvite: return 2
        case .reminderTime: return 2
        case .weeklyRecap: return 2
        case .studyExtras: return 3
        case .suggestedIntro: return 4
        case .proInvite: return 5
        case .motivationalPaywall: return 6
        }
    }

    static func enqueue(_ cover: HomeSoftCover, into queue: inout [HomeSoftCover], presented: HomeSoftCover?) {
        guard presented != cover, !queue.contains(cover) else { return }
        queue.append(cover)
        queue.sort { $0.priority < $1.priority }
    }

    static func next(from queue: inout [HomeSoftCover], presented: HomeSoftCover?, blocked: Bool) -> HomeSoftCover? {
        guard presented == nil, !blocked, !queue.isEmpty else { return nil }
        return queue.removeFirst()
    }
}
